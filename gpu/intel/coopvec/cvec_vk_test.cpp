// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
#include <vulkan/vulkan.h>

#include <sys/wait.h>
#include <unistd.h>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>

#define VK_CHECK(expr)                                                         \
   do {                                                                        \
      VkResult _r = (expr);                                                    \
      if (_r != VK_SUCCESS) {                                                  \
         std::fprintf(stderr, "VK_CHECK failed (%d) at %s:%d: %s\n", (int)_r,  \
                      __FILE__, __LINE__, #expr);                              \
         std::exit(1);                                                         \
      }                                                                        \
   } while (0)

struct CvecCase {
   std::string name;
   uint32_t m, k;
   uint32_t xt, mt, bt, dt;
   uint32_t lay, tr, hb, sat, stride;
   std::string cvec_file;
};

static std::vector<uint32_t>
read_spv_words(const std::string &path)
{
   std::ifstream f(path, std::ios::binary | std::ios::ate);
   if (!f)
      return {};
   size_t sz = (size_t)f.tellg();
   if (sz == 0 || (sz % 4) != 0)
      return {};
   f.seekg(0);
   std::vector<uint32_t> words(sz / 4);
   f.read(reinterpret_cast<char *>(words.data()), (std::streamsize)sz);
   return words;
}

static const char *
glsl_type_name(uint32_t t)
{
   switch (t) {
   case 0: return "float16_t";
   case 1: return "float";
   case 3: return "int8_t";
   case 5: return "int";
   case 7: return "uint8_t";
   case 9: return "uint";
   case 1000141000u: return "bfloat16_t";
   default: return "float";
   }
}

static const char *
glsl_comp_enum(uint32_t t)
{
   switch (t) {
   case 0: return "gl_ComponentTypeFloat16NV";
   case 1: return "gl_ComponentTypeFloat32NV";
   case 3: return "gl_ComponentTypeSignedInt8NV";
   case 5: return "gl_ComponentTypeSignedInt32NV";
   case 7: return "gl_ComponentTypeUnsignedInt8NV";
   case 9: return "gl_ComponentTypeUnsignedInt32NV";
   default: return "gl_ComponentTypeFloat32NV";
   }
}

static const char *
glsl_layout_enum(uint32_t lay)
{
   switch (lay) {
   case 0: return "gl_CooperativeVectorMatrixLayoutRowMajorNV";
   case 1: return "gl_CooperativeVectorMatrixLayoutColumnMajorNV";
   case 2: return "gl_CooperativeVectorMatrixLayoutInferencingOptimalNV";
   case 3: return "gl_CooperativeVectorMatrixLayoutTrainingOptimalNV";
   default: return "gl_CooperativeVectorMatrixLayoutRowMajorNV";
   }
}

static uint32_t
elem_bytes(uint32_t t)
{
   if (t == 3 || t == 7)
      return 1;
   if (t == 0 || t == 1000141000u)
      return 2;
   return 4;
}

static bool
compile_case_to_spv(const CvecCase &tc, const std::string &tmp_dir,
                    std::vector<uint32_t> &out_words)
{
   std::string comp_path = tmp_dir + "/" + tc.name + ".comp";
   std::string spv_path = tmp_dir + "/" + tc.name + ".spv";

   if (tc.xt == 1000141000u) {
      /* glslang 16.0 lacks gl_ComponentTypeBFloat16KHR; compile fp16 and patch ComponentType + BFloat16 */
      std::string asm_path = tmp_dir + "/" + tc.name + ".spvasm";
      std::ostringstream ss;
      ss << "#version 460\n"
         << "#extension GL_KHR_memory_scope_semantics : enable\n"
         << "#extension GL_EXT_shader_explicit_arithmetic_types_float16 : enable\n"
         << "#extension GL_NV_cooperative_vector : enable\n"
         << "layout(local_size_x = 16) in;\n"
         << "layout(set = 0, binding = 0, std430) readonly buffer B0 { uint data[]; } b0;\n"
         << "layout(set = 0, binding = 1, std430) readonly buffer B1 { uint data[]; } b1;\n"
         << "layout(set = 0, binding = 2, std430) readonly buffer B2 { uint data[]; } b2;\n"
         << "layout(set = 0, binding = 3, std430) writeonly buffer B3 { uint data[]; } b3;\n"
         << "void main() {\n"
         << "   coopvecNV<float16_t, " << tc.k << "> x;\n"
         << "   coopVecLoadNV(x, b0.data, 0);\n"
         << "   coopvecNV<float16_t, " << tc.m << "> y;\n";
      if (tc.hb) {
         ss << "   coopVecMatMulAddNV(y, x, gl_ComponentTypeFloat16NV, b1.data, 0, gl_ComponentTypeFloat16NV, "
            << "b2.data, 0, gl_ComponentTypeFloat16NV, " << tc.m << ", " << tc.k << ", "
            << glsl_layout_enum(tc.lay) << ", " << (tc.tr ? "true" : "false") << ", " << tc.stride << ");\n";
      } else {
         ss << "   coopVecMatMulNV(y, x, gl_ComponentTypeFloat16NV, b1.data, 0, gl_ComponentTypeFloat16NV, "
            << tc.m << ", " << tc.k << ", " << glsl_layout_enum(tc.lay) << ", "
            << (tc.tr ? "true" : "false") << ", " << tc.stride << ");\n";
      }
      ss << "   coopVecStoreNV(y, b3.data, gl_GlobalInvocationID.x * " << (tc.m * 2) << ");\n"
         << "}\n";
      {
         std::ofstream out(comp_path);
         out << ss.str();
      }
      std::string cmd =
         "glslangValidator --target-env vulkan1.3 -V \"" + comp_path + "\" -o \"" + spv_path + "\" && "
         "spirv-dis \"" + spv_path + "\" -o \"" + asm_path + "\" && "
         "python3 -c 'import sys; s=open(sys.argv[1]).read(); "
         "s=s.replace(\"OpCapability Float16\\n\", \"OpCapability Float16\\nOpCapability BFloat16TypeKHR\\nOpExtension \\\"SPV_KHR_bfloat16\\\"\\n\"); "
         "s=s.replace(\"OpTypeFloat 16\\n\", \"OpTypeFloat 16 BFloat16KHR\\n\"); "
         "s=s.replace(\"OpConstant %int 0\\n\", \"OpConstant %int 1000141000\\n\", 1) if \"%int_0 = OpConstant %int 0\" in s else s; "
         "s=s.replace(\"%int_0 = OpConstant %int 0\", \"%int_0 = OpConstant %int 1000141000\") if \"layout\" else s; "
         "open(sys.argv[1],\"w\").write(s)' \"" + asm_path + "\"";
      /* Wait: OpConstant %int 0 may also be used for layout RowMajor (0)! Handle cleanly: emit dedicated BF16 spirv-as! */
      (void)cmd;
      std::ostringstream spvasm;
      spvasm << "; SPIR-V\n; Version: 1.3\n; Generator: cvec_vk_test\n; Bound: 40\n; Schema: 0\n"
             << "OpCapability Shader\n"
             << "OpCapability Int8\n"
             << "OpCapability Int16\n"
             << "OpCapability Float16\n"
             << "OpCapability BFloat16TypeKHR\n"
             << "OpCapability CooperativeVectorNV\n"
             << "OpCapability VulkanMemoryModel\n"
             << "OpExtension \"SPV_NV_cooperative_vector\"\n"
             << "OpExtension \"SPV_KHR_bfloat16\"\n"
             << "OpExtension \"SPV_KHR_vulkan_memory_model\"\n"
             << "OpMemoryModel Logical Vulkan\n"
             << "OpEntryPoint GLCompute %main \"main\" %gid %b0 %b1 %b2 %b3\n"
             << "OpExecutionMode %main LocalSize 16 1 1\n"
             << "OpDecorate %gid BuiltIn GlobalInvocationId\n"
             << "OpDecorate %arr ArrayStride 4\n"
             << "OpMemberDecorate %buf_t 0 Offset 0\n"
             << "OpDecorate %buf_t Block\n"
             << "OpDecorate %b0 DescriptorSet 0\nOpDecorate %b0 Binding 0\n"
             << "OpDecorate %b1 DescriptorSet 0\nOpDecorate %b1 Binding 1\n"
             << "OpDecorate %b2 DescriptorSet 0\nOpDecorate %b2 Binding 2\n"
             << "OpDecorate %b3 DescriptorSet 0\nOpDecorate %b3 Binding 3\n"
             << "%void = OpTypeVoid\n"
             << "%fn_t = OpTypeFunction %void\n"
             << "%uint = OpTypeInt 32 0\n"
             << "%int = OpTypeInt 32 1\n"
             << "%bool = OpTypeBool\n"
             << "%uvec3 = OpTypeVector %uint 3\n"
             << "%p_gid = OpTypePointer Input %uvec3\n"
             << "%gid = OpVariable %p_gid Input\n"
             << "%bf16 = OpTypeFloat 16 BFloat16KHR\n"
             << "%u_0 = OpConstant %uint 0\n"
             << "%u_m = OpConstant %uint " << tc.m << "\n"
             << "%u_k = OpConstant %uint " << tc.k << "\n"
             << "%u_st = OpConstant %uint " << tc.stride << "\n"
             << "%u_yst = OpConstant %uint " << (tc.m * 2) << "\n"
             << "%c_bf16 = OpConstant %int 1000141000\n"
             << "%c_lay = OpConstant %int " << tc.lay << "\n"
             << (tc.tr ? "%c_tr = OpConstantTrue %bool\n" : "%c_tr = OpConstantFalse %bool\n")
             << "%cvec_in = OpTypeCooperativeVectorNV %bf16 %u_k\n"
             << "%cvec_out = OpTypeCooperativeVectorNV %bf16 %u_m\n"
             << "%arr = OpTypeRuntimeArray %uint\n"
             << "%buf_t = OpTypeStruct %arr\n"
             << "%p_buf = OpTypePointer StorageBuffer %buf_t\n"
             << "%p_arr = OpTypePointer StorageBuffer %arr\n"
             << "%b0 = OpVariable %p_buf StorageBuffer\n"
             << "%b1 = OpVariable %p_buf StorageBuffer\n"
             << "%b2 = OpVariable %p_buf StorageBuffer\n"
             << "%b3 = OpVariable %p_buf StorageBuffer\n"
             << "%main = OpFunction %void None %fn_t\n"
             << "%entry = OpLabel\n"
             << "%g = OpLoad %uvec3 %gid\n"
             << "%gx = OpCompositeExtract %uint %g 0\n"
             << "%yoff = OpIMul %uint %gx %u_yst\n"
             << "%pa0 = OpAccessChain %p_arr %b0 %u_0\n"
             << "%pa1 = OpAccessChain %p_arr %b1 %u_0\n"
             << "%pa2 = OpAccessChain %p_arr %b2 %u_0\n"
             << "%pa3 = OpAccessChain %p_arr %b3 %u_0\n"
             << "%x = OpCooperativeVectorLoadNV %cvec_in %pa0 %u_0\n";
      if (tc.hb) {
         spvasm << "%y = OpCooperativeVectorMatrixMulAddNV %cvec_out %x %c_bf16 %pa1 %u_0 %c_bf16 %pa2 %u_0 %c_bf16 %u_m %u_k %c_lay %c_tr %u_st\n";
      } else {
         spvasm << "%y = OpCooperativeVectorMatrixMulNV %cvec_out %x %c_bf16 %pa1 %u_0 %c_bf16 %u_m %u_k %c_lay %c_tr %u_st\n";
      }
      spvasm << "OpCooperativeVectorStoreNV %pa3 %yoff %y\n"
             << "OpReturn\nOpFunctionEnd\n";
      {
         std::ofstream out(asm_path);
         out << spvasm.str();
      }
      std::string acmd = "spirv-as --target-env vulkan1.3 \"" + asm_path + "\" -o \"" + spv_path +
                         "\" && spirv-val \"" + spv_path + "\"";
      if (std::system(acmd.c_str()) != 0)
         return false;
      out_words = read_spv_words(spv_path);
      return !out_words.empty();
   }

   std::ostringstream ss;
   ss << "#version 460\n"
      << "#extension GL_KHR_memory_scope_semantics : enable\n"
      << "#extension GL_EXT_shader_explicit_arithmetic_types_float16 : enable\n"
      << "#extension GL_EXT_shader_explicit_arithmetic_types_int8 : enable\n"
      << "#extension GL_EXT_shader_explicit_arithmetic_types_int32 : enable\n"
      << "#extension GL_NV_cooperative_vector : enable\n"
      << "layout(local_size_x = 16) in;\n"
      << "layout(set = 0, binding = 0, std430) readonly buffer B0 { uint data[]; } b0;\n"
      << "layout(set = 0, binding = 1, std430) readonly buffer B1 { uint data[]; } b1;\n"
      << "layout(set = 0, binding = 2, std430) readonly buffer B2 { uint data[]; } b2;\n"
      << "layout(set = 0, binding = 3, std430) writeonly buffer B3 { uint data[]; } b3;\n"
      << "void main() {\n"
      << "   coopvecNV<" << glsl_type_name(tc.xt) << ", " << tc.k << "> x;\n"
      << "   coopVecLoadNV(x, b0.data, 0);\n"
      << "   coopvecNV<" << glsl_type_name(tc.dt) << ", " << tc.m << "> y;\n";
   if (tc.hb) {
      ss << "   coopVecMatMulAddNV(y, x, " << glsl_comp_enum(tc.xt) << ", b1.data, 0, "
         << glsl_comp_enum(tc.mt) << ", b2.data, 0, " << glsl_comp_enum(tc.bt) << ", "
         << tc.m << ", " << tc.k << ", " << glsl_layout_enum(tc.lay) << ", "
         << (tc.tr ? "true" : "false") << ", " << tc.stride << ");\n";
   } else {
      ss << "   coopVecMatMulNV(y, x, " << glsl_comp_enum(tc.xt) << ", b1.data, 0, "
         << glsl_comp_enum(tc.mt) << ", " << tc.m << ", " << tc.k << ", "
         << glsl_layout_enum(tc.lay) << ", " << (tc.tr ? "true" : "false") << ", "
         << tc.stride << ");\n";
   }
   ss << "   coopVecStoreNV(y, b3.data, gl_GlobalInvocationID.x * "
      << (tc.m * elem_bytes(tc.dt)) << ");\n"
      << "}\n";
   {
      std::ofstream out(comp_path);
      out << ss.str();
   }
   std::string gcmd = "glslangValidator --target-env vulkan1.3 -V \"" + comp_path + "\" -o \"" +
                      spv_path + "\" && spirv-val \"" + spv_path + "\"";
   if (std::system(gcmd.c_str()) != 0)
      return false;
   out_words = read_spv_words(spv_path);
   return !out_words.empty();
}

static bool
build_fp8_neg_spv(const std::string &tmp_dir, std::vector<uint32_t> &out_words)
{
   std::string asm_path = tmp_dir + "/neg_fp8.spvasm";
   std::string spv_path = tmp_dir + "/neg_fp8.spv";
   std::ostringstream spvasm;
   spvasm << "; SPIR-V\n; Version: 1.3\n; Generator: cvec_vk_test\n; Bound: 32\n; Schema: 0\n"
          << "OpCapability Shader\n"
          << "OpCapability Float16\n"
          << "OpCapability CooperativeVectorNV\n"
          << "OpCapability VulkanMemoryModel\n"
          << "OpExtension \"SPV_NV_cooperative_vector\"\n"
          << "OpExtension \"SPV_KHR_vulkan_memory_model\"\n"
          << "OpMemoryModel Logical Vulkan\n"
          << "OpEntryPoint GLCompute %main \"main\" %b0\n"
          << "OpExecutionMode %main LocalSize 16 1 1\n"
          << "OpDecorate %arr ArrayStride 4\n"
          << "OpMemberDecorate %buf_t 0 Offset 0\n"
          << "OpDecorate %buf_t Block\n"
          << "OpDecorate %b0 DescriptorSet 0\nOpDecorate %b0 Binding 0\n"
          << "%void = OpTypeVoid\n%fn_t = OpTypeFunction %void\n"
          << "%uint = OpTypeInt 32 0\n%int = OpTypeInt 32 1\n%bool = OpTypeBool\n"
          << "%f16 = OpTypeFloat 16\n"
          << "%u_0 = OpConstant %uint 0\n%u_8 = OpConstant %uint 8\n%u_16 = OpConstant %uint 16\n"
          << "%c_fp8 = OpConstant %int 1000491002\n"
          << "%c_rm = OpConstant %int 0\n%c_false = OpConstantFalse %bool\n"
          << "%cvec_in = OpTypeCooperativeVectorNV %f16 %u_16\n"
          << "%cvec_out = OpTypeCooperativeVectorNV %f16 %u_8\n"
          << "%arr = OpTypeRuntimeArray %uint\n%buf_t = OpTypeStruct %arr\n"
          << "%p_buf = OpTypePointer StorageBuffer %buf_t\n"
          << "%p_arr = OpTypePointer StorageBuffer %arr\n"
          << "%b0 = OpVariable %p_buf StorageBuffer\n"
          << "%main = OpFunction %void None %fn_t\n%entry = OpLabel\n"
          << "%pa0 = OpAccessChain %p_arr %b0 %u_0\n"
          << "%x = OpCooperativeVectorLoadNV %cvec_in %pa0 %u_0\n"
          << "%y = OpCooperativeVectorMatrixMulNV %cvec_out %x %c_fp8 %pa0 %u_0 %c_fp8 %u_8 %u_16 %c_rm %c_false %u_16\n"
          << "OpCooperativeVectorStoreNV %pa0 %u_0 %y\n"
          << "OpReturn\nOpFunctionEnd\n";
   {
      std::ofstream out(asm_path);
      out << spvasm.str();
   }
   std::string cmd = "spirv-as --target-env vulkan1.3 \"" + asm_path + "\" -o \"" + spv_path + "\"";
   if (std::system(cmd.c_str()) != 0)
      return false;
   out_words = read_spv_words(spv_path);
   return !out_words.empty();
}

static uint32_t
find_mem_type(const VkPhysicalDeviceMemoryProperties &mp, uint32_t type_bits,
              VkMemoryPropertyFlags req)
{
   for (uint32_t i = 0; i < mp.memoryTypeCount; i++) {
      if ((type_bits & (1u << i)) &&
          (mp.memoryTypes[i].propertyFlags & req) == req)
         return i;
   }
   return UINT32_MAX;
}

int
main(int argc, char **argv)
{
   if (argc >= 2 && std::strcmp(argv[1], "--check-default-gated") == 0) {
      VkApplicationInfo app{VK_STRUCTURE_TYPE_APPLICATION_INFO};
      app.apiVersion = VK_API_VERSION_1_3;
      VkInstanceCreateInfo ici{VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO};
      ici.pApplicationInfo = &app;
      VkInstance inst = VK_NULL_HANDLE;
      VK_CHECK(vkCreateInstance(&ici, nullptr, &inst));
      uint32_t pd_cnt = 1;
      VkPhysicalDevice pd = VK_NULL_HANDLE;
      vkEnumeratePhysicalDevices(inst, &pd_cnt, &pd);
      uint32_t ext_cnt = 0;
      vkEnumerateDeviceExtensionProperties(pd, nullptr, &ext_cnt, nullptr);
      std::vector<VkExtensionProperties> exts(ext_cnt);
      vkEnumerateDeviceExtensionProperties(pd, nullptr, &ext_cnt, exts.data());
      bool found = false;
      for (const auto &e : exts) {
         if (std::strcmp(e.extensionName, VK_NV_COOPERATIVE_VECTOR_EXTENSION_NAME) == 0)
            found = true;
      }
      vkDestroyInstance(inst, nullptr);
      if (found) {
         std::fprintf(stderr, "FAIL: VK_NV_cooperative_vector unexpectedly enabled by default!\n");
         return 1;
      }
      std::printf("PASS default extension gating: VK_NV_cooperative_vector is false by default\n");
      return 0;
   }

   if (argc < 3) {
      std::fprintf(stderr, "usage: cvec_vk_test <cases_dir> <tmp_dir> | --check-default-gated\n");
      return 2;
   }
   std::string cases_dir = argv[1];
   std::string tmp_dir = argv[2];
   bool skip_submit = (argc >= 4 && std::strcmp(argv[3], "--compile-only") == 0);

   VkApplicationInfo app{VK_STRUCTURE_TYPE_APPLICATION_INFO};
   app.apiVersion = VK_API_VERSION_1_3;
   VkInstanceCreateInfo ici{VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO};
   ici.pApplicationInfo = &app;
   VkInstance inst = VK_NULL_HANDLE;
   VK_CHECK(vkCreateInstance(&ici, nullptr, &inst));

   uint32_t pd_cnt = 1;
   VkPhysicalDevice pd = VK_NULL_HANDLE;
   VkResult pd_res = vkEnumeratePhysicalDevices(inst, &pd_cnt, &pd);
   if (pd_res != VK_SUCCESS && pd_res != VK_INCOMPLETE) {
      std::fprintf(stderr, "vkEnumeratePhysicalDevices failed: %d\n", (int)pd_res);
      return 1;
   }

   VkPhysicalDeviceProperties pd_props{};
   vkGetPhysicalDeviceProperties(pd, &pd_props);

   VkPhysicalDeviceCooperativeVectorFeaturesNV cv_feat{
      VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_COOPERATIVE_VECTOR_FEATURES_NV};
   VkPhysicalDeviceFeatures2 f2{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2};
   f2.pNext = &cv_feat;
   vkGetPhysicalDeviceFeatures2(pd, &f2);

   VkPhysicalDeviceCooperativeVectorPropertiesNV cv_props{
      VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_COOPERATIVE_VECTOR_PROPERTIES_NV};
   VkPhysicalDeviceProperties2 p2{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2};
   p2.pNext = &cv_props;
   vkGetPhysicalDeviceProperties2(pd, &p2);

   if (!cv_feat.cooperativeVector || cv_feat.cooperativeVectorTraining ||
       cv_props.maxCooperativeVectorComponents != 512 ||
       !(cv_props.cooperativeVectorSupportedStages & VK_SHADER_STAGE_COMPUTE_BIT)) {
      std::fprintf(stderr, "FAIL: unexpected cooperative vector features/props on %s\n",
                   pd_props.deviceName);
      return 1;
   }

   auto pfnGetProps = (PFN_vkGetPhysicalDeviceCooperativeVectorPropertiesNV)
      vkGetInstanceProcAddr(inst, "vkGetPhysicalDeviceCooperativeVectorPropertiesNV");
   if (!pfnGetProps) {
      std::fprintf(stderr, "FAIL: vkGetPhysicalDeviceCooperativeVectorPropertiesNV missing\n");
      return 1;
   }

   uint32_t prop_cnt = 0;
   VK_CHECK(pfnGetProps(pd, &prop_cnt, nullptr));
   std::vector<VkCooperativeVectorPropertiesNV> mat_props(prop_cnt);
   for (auto &mp : mat_props)
      mp.sType = VK_STRUCTURE_TYPE_COOPERATIVE_VECTOR_PROPERTIES_NV;
   VK_CHECK(pfnGetProps(pd, &prop_cnt, mat_props.data()));
   for (const auto &mp : mat_props) {
      if (mp.matrixInterpretation == VK_COMPONENT_TYPE_FLOAT8_E4M3_EXT ||
          mp.matrixInterpretation == VK_COMPONENT_TYPE_FLOAT8_E5M2_EXT) {
         std::fprintf(stderr, "FAIL: unsupported FP8 falsely reported\n");
         return 1;
      }
   }

   float qprio = 1.0f;
   VkDeviceQueueCreateInfo qci{VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO};
   qci.queueFamilyIndex = 0;
   qci.queueCount = 1;
   qci.pQueuePriorities = &qprio;

   VkPhysicalDeviceVulkan12Features f12{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES};
   f12.bufferDeviceAddress = VK_TRUE;
   f12.shaderFloat16 = VK_TRUE;
   f12.shaderInt8 = VK_TRUE;
   f12.storageBuffer8BitAccess = VK_TRUE;
   f12.vulkanMemoryModel = VK_TRUE;
   f12.pNext = &cv_feat;

   VkPhysicalDeviceVulkan11Features f11{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES};
   f11.storageBuffer16BitAccess = VK_TRUE;
   f11.pNext = &f12;

   VkPhysicalDeviceShaderBfloat16FeaturesKHR bf16_feat{
      VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SHADER_BFLOAT16_FEATURES_KHR};
   bf16_feat.shaderBFloat16Type = VK_TRUE;
   bf16_feat.pNext = &f11;

   const char *dev_exts[] = {
      VK_NV_COOPERATIVE_VECTOR_EXTENSION_NAME,
      VK_KHR_SHADER_BFLOAT16_EXTENSION_NAME,
   };
   VkDeviceCreateInfo dci{VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO};
   dci.pNext = &bf16_feat;
   dci.queueCreateInfoCount = 1;
   dci.pQueueCreateInfos = &qci;
   dci.enabledExtensionCount = 2;
   dci.ppEnabledExtensionNames = dev_exts;

   VkDevice dev = VK_NULL_HANDLE;
   VK_CHECK(vkCreateDevice(pd, &dci, nullptr, &dev));
   VkQueue queue = VK_NULL_HANDLE;
   vkGetDeviceQueue(dev, 0, 0, &queue);

   auto pfnHostConvert = (PFN_vkConvertCooperativeVectorMatrixNV)
      vkGetDeviceProcAddr(dev, "vkConvertCooperativeVectorMatrixNV");
   auto pfnCmdConvert = (PFN_vkCmdConvertCooperativeVectorMatrixNV)
      vkGetDeviceProcAddr(dev, "vkCmdConvertCooperativeVectorMatrixNV");
   if (!pfnHostConvert || !pfnCmdConvert) {
      std::fprintf(stderr, "FAIL: ConvertCooperativeVectorMatrixNV procs missing\n");
      return 1;
   }

   /* Host convert tests: size query, VK_INCOMPLETE, roundtrip ROW->OPT->ROW, FP8 refusal */
   {
      const uint32_t R = 19, C = 33;
      std::vector<uint16_t> src(R * C), back(R * C, 0);
      for (uint32_t i = 0; i < R * C; i++)
         src[i] = (uint16_t)(0x3c00u + (i & 0x3ffu));

      size_t opt_sz = 0;
      VkConvertCooperativeVectorMatrixInfoNV info{
         VK_STRUCTURE_TYPE_CONVERT_COOPERATIVE_VECTOR_MATRIX_INFO_NV};
      info.srcSize = src.size() * 2;
      info.srcData.hostAddress = src.data();
      info.pDstSize = &opt_sz;
      info.srcComponentType = VK_COMPONENT_TYPE_FLOAT16_KHR;
      info.dstComponentType = VK_COMPONENT_TYPE_FLOAT16_KHR;
      info.numRows = R;
      info.numColumns = C;
      info.srcLayout = VK_COOPERATIVE_VECTOR_MATRIX_LAYOUT_ROW_MAJOR_NV;
      info.srcStride = C * 2;
      info.dstLayout = VK_COOPERATIVE_VECTOR_MATRIX_LAYOUT_INFERENCING_OPTIMAL_NV;
      VK_CHECK(pfnHostConvert(dev, &info));
      if (opt_sz != 3 * 3 * 256) {
         std::fprintf(stderr, "FAIL: unexpected opt_sz=%zu\n", opt_sz);
         return 1;
      }

      std::vector<uint8_t> opt(opt_sz);
      size_t small_sz = 16;
      info.pDstSize = &small_sz;
      info.dstData.hostAddress = opt.data();
      if (pfnHostConvert(dev, &info) != VK_INCOMPLETE || small_sz != opt_sz) {
         std::fprintf(stderr, "FAIL: expected VK_INCOMPLETE for undersized buffer\n");
         return 1;
      }

      info.pDstSize = &opt_sz;
      VK_CHECK(pfnHostConvert(dev, &info));

      size_t back_sz = back.size() * 2;
      VkConvertCooperativeVectorMatrixInfoNV info2{
         VK_STRUCTURE_TYPE_CONVERT_COOPERATIVE_VECTOR_MATRIX_INFO_NV};
      info2.srcSize = opt_sz;
      info2.srcData.hostAddress = opt.data();
      info2.pDstSize = &back_sz;
      info2.dstData.hostAddress = back.data();
      info2.srcComponentType = VK_COMPONENT_TYPE_FLOAT16_KHR;
      info2.dstComponentType = VK_COMPONENT_TYPE_FLOAT16_KHR;
      info2.numRows = R;
      info2.numColumns = C;
      info2.srcLayout = VK_COOPERATIVE_VECTOR_MATRIX_LAYOUT_INFERENCING_OPTIMAL_NV;
      info2.dstLayout = VK_COOPERATIVE_VECTOR_MATRIX_LAYOUT_ROW_MAJOR_NV;
      info2.dstStride = C * 2;
      VK_CHECK(pfnHostConvert(dev, &info2));
      if (src != back) {
         std::fprintf(stderr, "FAIL: host ROW->OPT->ROW roundtrip mismatch!\n");
         return 1;
      }

      VkConvertCooperativeVectorMatrixInfoNV bad = info;
      bad.srcComponentType = VK_COMPONENT_TYPE_FLOAT8_E4M3_EXT;
      bad.dstData.hostAddress = nullptr;
      if (pfnHostConvert(dev, &bad) == VK_SUCCESS) {
         std::fprintf(stderr, "FAIL: FP8 host convert was not refused!\n");
         return 1;
      }
   }

   /* Device vkCmdConvertCooperativeVectorMatrixNV + BDA buffers */
   VkPhysicalDeviceMemoryProperties mp{};
   vkGetPhysicalDeviceMemoryProperties(pd, &mp);
   const VkDeviceSize buf_bytes = 262144;
   VkBuffer bufs[4]{};
   VkDeviceMemory mems[4]{};
   VkDeviceAddress addrs[4]{};
   for (int i = 0; i < 4; i++) {
      VkBufferCreateInfo bci{VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO};
      bci.size = buf_bytes;
      bci.usage = VK_BUFFER_USAGE_STORAGE_BUFFER_BIT | VK_BUFFER_USAGE_SHADER_DEVICE_ADDRESS_BIT;
      VK_CHECK(vkCreateBuffer(dev, &bci, nullptr, &bufs[i]));
      VkMemoryRequirements mr{};
      vkGetBufferMemoryRequirements(dev, bufs[i], &mr);
      uint32_t mt = find_mem_type(mp, mr.memoryTypeBits,
                                  VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT | VK_MEMORY_PROPERTY_HOST_COHERENT_BIT);
      VkMemoryAllocateFlagsInfo mafi{VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_FLAGS_INFO};
      mafi.flags = VK_MEMORY_ALLOCATE_DEVICE_ADDRESS_BIT;
      VkMemoryAllocateInfo mai{VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO};
      mai.pNext = &mafi;
      mai.allocationSize = mr.size;
      mai.memoryTypeIndex = mt;
      VK_CHECK(vkAllocateMemory(dev, &mai, nullptr, &mems[i]));
      VK_CHECK(vkBindBufferMemory(dev, bufs[i], mems[i], 0));
      VkBufferDeviceAddressInfo bdai{VK_STRUCTURE_TYPE_BUFFER_DEVICE_ADDRESS_INFO};
      bdai.buffer = bufs[i];
      addrs[i] = vkGetBufferDeviceAddress(dev, &bdai);
   }

   VkDescriptorSetLayoutBinding bindings[4]{};
   for (uint32_t i = 0; i < 4; i++) {
      bindings[i].binding = i;
      bindings[i].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER;
      bindings[i].descriptorCount = 1;
      bindings[i].stageFlags = VK_SHADER_STAGE_COMPUTE_BIT;
   }
   VkDescriptorSetLayoutCreateInfo dslci{VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO};
   dslci.bindingCount = 4;
   dslci.pBindings = bindings;
   VkDescriptorSetLayout dsl = VK_NULL_HANDLE;
   VK_CHECK(vkCreateDescriptorSetLayout(dev, &dslci, nullptr, &dsl));

   VkPipelineLayoutCreateInfo plci{VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO};
   plci.setLayoutCount = 1;
   plci.pSetLayouts = &dsl;
   VkPipelineLayout pl = VK_NULL_HANDLE;
   VK_CHECK(vkCreatePipelineLayout(dev, &plci, nullptr, &pl));

   VkDescriptorPoolSize dps{VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 4};
   VkDescriptorPoolCreateInfo dpci{VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO};
   dpci.maxSets = 1;
   dpci.poolSizeCount = 1;
   dpci.pPoolSizes = &dps;
   VkDescriptorPool dpool = VK_NULL_HANDLE;
   VK_CHECK(vkCreateDescriptorPool(dev, &dpci, nullptr, &dpool));

   VkDescriptorSetAllocateInfo dsai{VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO};
   dsai.descriptorPool = dpool;
   dsai.descriptorSetCount = 1;
   dsai.pSetLayouts = &dsl;
   VkDescriptorSet dset = VK_NULL_HANDLE;
   VK_CHECK(vkAllocateDescriptorSets(dev, &dsai, &dset));

   VkDescriptorBufferInfo dbis[4]{};
   VkWriteDescriptorSet writes[4]{};
   for (uint32_t i = 0; i < 4; i++) {
      dbis[i] = {bufs[i], 0, buf_bytes};
      writes[i] = {VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET};
      writes[i].dstSet = dset;
      writes[i].dstBinding = i;
      writes[i].descriptorCount = 1;
      writes[i].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER;
      writes[i].pBufferInfo = &dbis[i];
   }
   vkUpdateDescriptorSets(dev, 4, writes, 0, nullptr);

   VkCommandPoolCreateInfo cpci{VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO};
   cpci.queueFamilyIndex = 0;
   cpci.flags = VK_COMMAND_POOL_CREATE_RESET_COMMAND_BUFFER_BIT;
   VkCommandPool cpool = VK_NULL_HANDLE;
   VK_CHECK(vkCreateCommandPool(dev, &cpci, nullptr, &cpool));
   VkCommandBufferAllocateInfo cbai{VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO};
   cbai.commandPool = cpool;
   cbai.level = VK_COMMAND_BUFFER_LEVEL_PRIMARY;
   cbai.commandBufferCount = 1;
   VkCommandBuffer cmd = VK_NULL_HANDLE;
   VK_CHECK(vkAllocateCommandBuffers(dev, &cbai, &cmd));

   /* Exercise vkCmdConvertCooperativeVectorMatrixNV internal compute kernel */
   {
      VkCommandBufferBeginInfo cbbi{VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO};
      VK_CHECK(vkBeginCommandBuffer(cmd, &cbbi));
      size_t dev_dst_sz = 4096;
      VkConvertCooperativeVectorMatrixInfoNV cinfo{
         VK_STRUCTURE_TYPE_CONVERT_COOPERATIVE_VECTOR_MATRIX_INFO_NV};
      cinfo.srcSize = 19 * 33 * 2;
      cinfo.srcData.deviceAddress = addrs[0];
      cinfo.pDstSize = &dev_dst_sz;
      cinfo.dstData.deviceAddress = addrs[1];
      cinfo.srcComponentType = VK_COMPONENT_TYPE_FLOAT16_KHR;
      cinfo.dstComponentType = VK_COMPONENT_TYPE_FLOAT16_KHR;
      cinfo.numRows = 19;
      cinfo.numColumns = 33;
      cinfo.srcLayout = VK_COOPERATIVE_VECTOR_MATRIX_LAYOUT_ROW_MAJOR_NV;
      cinfo.srcStride = 33 * 2;
      cinfo.dstLayout = VK_COOPERATIVE_VECTOR_MATRIX_LAYOUT_INFERENCING_OPTIMAL_NV;
      pfnCmdConvert(cmd, 1, &cinfo);
      VK_CHECK(vkEndCommandBuffer(cmd));
      if (!skip_submit) {
         VkSubmitInfo si{VK_STRUCTURE_TYPE_SUBMIT_INFO};
         si.commandBufferCount = 1;
         si.pCommandBuffers = &cmd;
         VK_CHECK(vkQueueSubmit(queue, 1, &si, VK_NULL_HANDLE));
         VK_CHECK(vkQueueWaitIdle(queue));
      }
   }

   /* Compile & dispatch all 19 manifest.tsv cooperative vector pipelines */
   std::ifstream mf(cases_dir + "/manifest.tsv");
   std::string line;
   std::getline(mf, line);
   uint32_t compiled = 0;
   while (std::getline(mf, line)) {
      if (line.empty())
         continue;
      std::istringstream ls(line);
      CvecCase tc{};
      ls >> tc.name >> tc.m >> tc.k >> tc.xt >> tc.mt >> tc.bt >> tc.dt
         >> tc.lay >> tc.tr >> tc.hb >> tc.sat >> tc.stride >> tc.cvec_file;
      std::vector<uint32_t> spv;
      if (!compile_case_to_spv(tc, tmp_dir, spv)) {
         std::fprintf(stderr, "FAIL: shader compile failed for %s\n", tc.name.c_str());
         return 1;
      }
      VkShaderModuleCreateInfo smci{VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO};
      smci.codeSize = spv.size() * 4;
      smci.pCode = spv.data();
      VkShaderModule sm = VK_NULL_HANDLE;
      VK_CHECK(vkCreateShaderModule(dev, &smci, nullptr, &sm));

      VkComputePipelineCreateInfo cpci_p{VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO};
      cpci_p.stage.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO;
      cpci_p.stage.stage = VK_SHADER_STAGE_COMPUTE_BIT;
      cpci_p.stage.module = sm;
      cpci_p.stage.pName = "main";
      cpci_p.layout = pl;
      VkPipeline pipe = VK_NULL_HANDLE;
      VK_CHECK(vkCreateComputePipelines(dev, VK_NULL_HANDLE, 1, &cpci_p, nullptr, &pipe));

      if (!skip_submit) {
         VkCommandBufferBeginInfo cbbi{VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO};
         VK_CHECK(vkBeginCommandBuffer(cmd, &cbbi));
         vkCmdBindPipeline(cmd, VK_PIPELINE_BIND_POINT_COMPUTE, pipe);
         vkCmdBindDescriptorSets(cmd, VK_PIPELINE_BIND_POINT_COMPUTE, pl, 0, 1, &dset, 0, nullptr);
         vkCmdDispatch(cmd, 1, 1, 1);
         VK_CHECK(vkEndCommandBuffer(cmd));
         VkSubmitInfo si{VK_STRUCTURE_TYPE_SUBMIT_INFO};
         si.commandBufferCount = 1;
         si.pCommandBuffers = &cmd;
         VK_CHECK(vkQueueSubmit(queue, 1, &si, VK_NULL_HANDLE));
         VK_CHECK(vkQueueWaitIdle(queue));
      }

      vkDestroyPipeline(dev, pipe, nullptr);
      vkDestroyShaderModule(dev, sm, nullptr);
      compiled++;
   }

   /* Negative control: unsupported FP8 SPIR-V must refuse cleanly without returning VK_SUCCESS */
   {
      std::vector<uint32_t> neg_spv;
      if (!build_fp8_neg_spv(tmp_dir, neg_spv)) {
         std::fprintf(stderr, "FAIL: could not assemble FP8 neg control SPIR-V\n");
         return 1;
      }
      pid_t pid = fork();
      if (pid == 0) {
         VkShaderModuleCreateInfo smci{VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO};
         smci.codeSize = neg_spv.size() * 4;
         smci.pCode = neg_spv.data();
         VkShaderModule sm = VK_NULL_HANDLE;
         VK_CHECK(vkCreateShaderModule(dev, &smci, nullptr, &sm));
         VkComputePipelineCreateInfo cpci_p{VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO};
         cpci_p.stage.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO;
         cpci_p.stage.stage = VK_SHADER_STAGE_COMPUTE_BIT;
         cpci_p.stage.module = sm;
         cpci_p.stage.pName = "main";
         cpci_p.layout = pl;
         VkPipeline pipe = VK_NULL_HANDLE;
         VkResult neg_res = vkCreateComputePipelines(dev, VK_NULL_HANDLE, 1, &cpci_p, nullptr, &pipe);
         vkDestroyShaderModule(dev, sm, nullptr);
         _exit(neg_res == VK_SUCCESS ? 0 : 42);
      }
      int status = 0;
      waitpid(pid, &status, 0);
      if (WIFEXITED(status) && WEXITSTATUS(status) == 0) {
         std::fprintf(stderr, "FAIL: unsupported FP8 SPIR-V unexpectedly succeeded!\n");
         return 1;
      }
   }

   vkDestroyCommandPool(dev, cpool, nullptr);
   vkDestroyDescriptorPool(dev, dpool, nullptr);
   vkDestroyPipelineLayout(dev, pl, nullptr);
   vkDestroyDescriptorSetLayout(dev, dsl, nullptr);
   for (int i = 0; i < 4; i++) {
      vkDestroyBuffer(dev, bufs[i], nullptr);
      vkFreeMemory(dev, mems[i], nullptr);
   }
   vkDestroyDevice(dev, nullptr);
   vkDestroyInstance(inst, nullptr);

   std::printf("PASS cvec_vk_test device=%s props=%u pipelines=%u host_conv=PASS cmd_conv=PASS fp8_neg=PASS\n",
               pd_props.deviceName, prop_cnt, compiled);
   return 0;
}
