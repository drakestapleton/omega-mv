// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
/* The SHA-256 API (sha256_ctx, SHA256_DIGEST_SIZE, SHA256_BLOCK_SIZE, sha256_init/update/final/hash).
 * Everything is generated: om/sha256/sha256-om2.om (OM-2) exports the four functions, bound through the
 * omega-bridge native call ABI v2 as omega2_sha256_*; src/omega_api_decl.h declares sha256_ctx from the
 * unit's `layout shactx` and the four sha256_* functions, which src/omega_om_units.c defines as calls of
 * omega2_sha256_* (abort() on a nonzero status). Regenerate with om/units.sh. No hashing logic lives in C. */

#ifndef OMEGA_SHA256_H
#define OMEGA_SHA256_H
#include "omega_api_decl.h"
#endif /* OMEGA_SHA256_H */
