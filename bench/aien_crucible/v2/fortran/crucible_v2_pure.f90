! AIEN Crucible v2.0 - Fortran 2018 + OpenMP competitor (zero external libraries / zero C shims).
! Compile (macOS):
!   SDK=$(xcrun --show-sdk-path)
!   gfortran -O3 -fwrapv -fno-range-check -ffp-contract=off -fno-fast-math \
!     -fno-associative-math -fopenmp -cpp -isysroot "$SDK" -Wl,-syslibroot,"$SDK" \
!     bench/aien_crucible/v2/fortran/crucible_v2_pure.f90 -o crucible_v2_fortran
! Compile (Linux):
!   gfortran -O3 -fwrapv -fno-range-check -ffp-contract=off -fno-fast-math \
!     -fno-associative-math -fopenmp -cpp \
!     bench/aien_crucible/v2/fortran/crucible_v2_pure.f90 -o crucible_v2_fortran
!
! Optional compile-time mutant flags: -DMUTANT_M01 .. -DMUTANT_M07, -DMUTANT_M09 .. -DMUTANT_M14
! M08 reports status=MISSING_PRIMITIVE(sockets) because standard Fortran 2018 lacks
! TCP sockets, POSIX pipes, fsync, and atomic rename without C FFI shims.

module mod_common
  use iso_fortran_env, only: int8, int16, int32, int64, real32, real64
  implicit none

  integer(int64), parameter :: C_GAMMA = int(z'9e3779b97f4a7c15', int64)
  integer(int64), parameter :: C_M1    = int(z'bf58476d1ce4e5b9', int64)
  integer(int64), parameter :: C_M2    = int(z'94d049bb133111eb', int64)
  integer(int64), parameter :: C_SUB   = int(z'd2b74407b1ce6e93', int64)
  integer(int64), parameter :: C_SIGN64 = int(z'8000000000000000', int64)
  integer(int64), parameter :: C_ALL1  = int(z'ffffffffffffffff', int64)
  integer(int32), parameter :: C_SIGN32 = int(z'80000000', int32)
  character(len=16), parameter :: HEX_DIGITS = '0123456789abcdef'

  integer(int64), parameter :: DEFAULT_SEED = int(z'4149454e43525543', int64)

contains

  pure logical function ult64(a, b)
    integer(int64), intent(in) :: a, b
    ult64 = ieor(a, C_SIGN64) < ieor(b, C_SIGN64)
  end function

  pure logical function ule64(a, b)
    integer(int64), intent(in) :: a, b
    ule64 = (a == b) .or. ult64(a, b)
  end function

  pure logical function ult32(a, b)
    integer(int32), intent(in) :: a, b
    ult32 = ieor(a, C_SIGN32) < ieor(b, C_SIGN32)
  end function

  pure integer(int64) function udiv64(a, b)
    integer(int64), intent(in) :: a, b
    integer(int64) :: q, r, bit
    integer :: i
    if (b == 0_int64) then
      udiv64 = 0_int64
      return
    end if
    if (a >= 0_int64 .and. b > 0_int64) then
      udiv64 = a / b
      return
    end if
    if (b < 0_int64) then
      if (ult64(a, b)) then
        udiv64 = 0_int64
      else
        udiv64 = 1_int64
      end if
      return
    end if
    ! a < 0 (unsigned >= 2^63), b > 0
    q = shiftr(a, 1) / b
    r = a - (q * 2_int64) * b
    q = q * 2_int64
    do while (ult64(r, 0_int64) .and. .false.)
      ! dummy
    end do
    do while (.not. ult64(r, b))
      r = r - b
      q = q + 1_int64
    end do
    udiv64 = q
  end function

  pure integer(int64) function urem64(a, b)
    integer(int64), intent(in) :: a, b
    integer(int64) :: q, r
    if (b == 0_int64) then
      urem64 = 0_int64
      return
    end if
    if (a >= 0_int64 .and. b > 0_int64) then
      urem64 = mod(a, b)
      return
    end if
    if (b < 0_int64) then
      if (ult64(a, b)) then
        urem64 = a
      else
        urem64 = a - b
      end if
      return
    end if
    q = shiftr(a, 1) / b
    r = a - (q * 2_int64) * b
    do while (.not. ult64(r, b))
      r = r - b
    end do
    urem64 = r
  end function

  pure integer(int64) function sm64_mix(x)
    integer(int64), intent(in) :: x
    integer(int64) :: z
    z = x
    z = ieor(z, shiftr(z, 30)) * C_M1
    z = ieor(z, shiftr(z, 27)) * C_M2
    sm64_mix = ieor(z, shiftr(z, 31))
  end function

  integer(int64) function sm64_next(s)
    integer(int64), intent(inout) :: s
    s = s + C_GAMMA
    sm64_next = sm64_mix(s)
  end function

  pure integer(int64) function mod_seed(base_seed, mod_id)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: mod_id
    if (mod_id == 1) then
      mod_seed = base_seed
    else
      mod_seed = sm64_mix(ieor(base_seed, int(mod_id, int64) * C_GAMMA))
    end if
  end function

  pure integer(int32) function u8_i32(b)
    integer(int8), intent(in) :: b
    u8_i32 = iand(int(b, int32), 255)
  end function

  pure integer(int64) function u8_i64(b)
    integer(int8), intent(in) :: b
    u8_i64 = iand(int(b, int64), 255_int64)
  end function

  pure integer(int8) function to_i8(v)
    integer, intent(in) :: v
    integer :: x
    x = iand(v, 255)
    if (x >= 128) then
      to_i8 = int(x - 256, int8)
    else
      to_i8 = int(x, int8)
    end if
  end function

  pure integer(int8) function to_i8_i64(v)
    integer(int64), intent(in) :: v
    integer :: x
    x = int(iand(v, 255_int64))
    if (x >= 128) then
      to_i8_i64 = int(x - 256, int8)
    else
      to_i8_i64 = int(x, int8)
    end if
  end function

  pure integer(int64) function rotl64(x, r)
    integer(int64), intent(in) :: x
    integer, intent(in) :: r
    if (r == 0) then
      rotl64 = x
    else
      rotl64 = ior(shiftl(x, r), shiftr(x, 64 - r))
    end if
  end function

  pure integer(int64) function rotr64(x, r)
    integer(int64), intent(in) :: x
    integer, intent(in) :: r
    if (r == 0) then
      rotr64 = x
    else
      rotr64 = ior(shiftr(x, r), shiftl(x, 64 - r))
    end if
  end function

  pure integer(int32) function rotl32(x, r)
    integer(int32), intent(in) :: x
    integer, intent(in) :: r
    if (r == 0) then
      rotl32 = x
    else
      rotl32 = ior(shiftl(x, r), shiftr(x, 32 - r))
    end if
  end function

  pure integer(int32) function rotr32(x, r)
    integer(int32), intent(in) :: x
    integer, intent(in) :: r
    if (r == 0) then
      rotr32 = x
    else
      rotr32 = ior(shiftr(x, r), shiftl(x, 32 - r))
    end if
  end function

  pure subroutine put_u32_le_bytes(buf, off, v)
    integer(int8), intent(inout) :: buf(0:*)
    integer(int64), intent(in) :: off
    integer(int32), intent(in) :: v
    integer :: i
    do i = 0, 3
      buf(off + i) = to_i8(int(iand(shiftr(v, i * 8), 255)))
    end do
  end subroutine

  pure subroutine put_u64_le_bytes(buf, off, v)
    integer(int8), intent(inout) :: buf(0:*)
    integer(int64), intent(in) :: off, v
    integer :: i
    do i = 0, 7
      buf(off + i) = to_i8_i64(iand(shiftr(v, i * 8), 255_int64))
    end do
  end subroutine

  pure integer(int32) function get_u32_le_bytes(buf, off)
    integer(int8), intent(in) :: buf(0:*)
    integer(int64), intent(in) :: off
    get_u32_le_bytes = ior(ior(u8_i32(buf(off)), shiftl(u8_i32(buf(off+1)), 8)), &
                           ior(shiftl(u8_i32(buf(off+2)), 16), shiftl(u8_i32(buf(off+3)), 24)))
  end function

  pure integer(int64) function get_u64_le_bytes(buf, off)
    integer(int8), intent(in) :: buf(0:*)
    integer(int64), intent(in) :: off
    integer(int64) :: r
    integer :: i
    r = 0_int64
    do i = 0, 7
      r = ior(r, shiftl(u8_i64(buf(off + i)), i * 8))
    end do
    get_u64_le_bytes = r
  end function

  pure subroutine bytes_to_hex(raw, n, hex_out)
    integer(int8), intent(in) :: raw(0:*)
    integer, intent(in) :: n
    character(len=*), intent(out) :: hex_out
    integer :: i, b
    do i = 0, n - 1
      b = u8_i32(raw(i))
      hex_out(i*2+1:i*2+1) = HEX_DIGITS(shiftr(b, 4)+1 : shiftr(b, 4)+1)
      hex_out(i*2+2:i*2+2) = HEX_DIGITS(iand(b, 15)+1  : iand(b, 15)+1)
    end do
  end subroutine

  pure subroutine u64_to_hex16(v, hex_out)
    integer(int64), intent(in) :: v
    character(len=16), intent(out) :: hex_out
    integer :: i, d
    do i = 0, 15
      d = int(iand(shiftr(v, (15 - i) * 4), 15_int64))
      hex_out(i+1:i+1) = HEX_DIGITS(d+1:d+1)
    end do
  end subroutine

  pure subroutine u32_to_hex8(v, hex_out)
    integer(int32), intent(in) :: v
    character(len=8), intent(out) :: hex_out
    integer :: i, d
    do i = 0, 7
      d = iand(shiftr(v, (7 - i) * 4), 15)
      hex_out(i+1:i+1) = HEX_DIGITS(d+1:d+1)
    end do
  end subroutine

  subroutine parse_hex_u64(s, val, ok)
    character(len=*), intent(in) :: s
    integer(int64), intent(out) :: val
    logical, intent(out) :: ok
    integer :: i, n, start, d
    character :: c
    character(len=:), allocatable :: t
    t = trim(adjustl(s))
    n = len(t)
    ok = .false.
    val = 0_int64
    if (n == 0) return
    start = 1
    if (n >= 2 .and. t(1:1) == '0' .and. (t(2:2) == 'x' .or. t(2:2) == 'X')) then
      start = 3
    end if
    if (start > n .or. (n - start + 1) > 16) return
    do i = start, n
      c = t(i:i)
      if (c >= '0' .and. c <= '9') then
        d = iachar(c) - iachar('0')
      else if (c >= 'a' .and. c <= 'f') then
        d = iachar(c) - iachar('a') + 10
      else if (c >= 'A' .and. c <= 'F') then
        d = iachar(c) - iachar('A') + 10
      else
        return
      end if
      val = ior(shiftl(val, 4), int(d, int64))
    end do
    ok = .true.
  end subroutine

  real(real64) function now_ms()
    integer(int64) :: c, r
    call system_clock(c, r)
    if (r > 0_int64) then
      now_ms = real(c, real64) * 1000.0_real64 / real(r, real64)
    else
      now_ms = 0.0_real64
    end if
  end function

  integer(int64) function now_ticks()
    integer(int64) :: c
    call system_clock(c)
    now_ticks = c
  end function

  integer(int64) function clock_rate()
    integer(int64) :: c, r
    call system_clock(c, r)
    clock_rate = r
  end function

  pure subroutine fmt_i64(v, buf, nlen)
    integer(int64), intent(in) :: v
    integer(int8), intent(out) :: buf(0:*)
    integer, intent(out) :: nlen
    integer(int64) :: x
    integer(int8) :: tmp(0:23)
    integer :: p, i
    logical :: neg
    if (v == 0_int64) then
      buf(0) = int(iachar('0'), int8)
      nlen = 1
      return
    end if
    neg = (v < 0_int64)
    if (v == C_SIGN64) then
      buf(0:19) = [ int(iachar('-'),int8), int(iachar('9'),int8), int(iachar('2'),int8), int(iachar('2'),int8), &
                    int(iachar('3'),int8), int(iachar('3'),int8), int(iachar('7'),int8), int(iachar('2'),int8), &
                    int(iachar('0'),int8), int(iachar('3'),int8), int(iachar('6'),int8), int(iachar('8'),int8), &
                    int(iachar('5'),int8), int(iachar('4'),int8), int(iachar('7'),int8), int(iachar('7'),int8), &
                    int(iachar('5'),int8), int(iachar('8'),int8), int(iachar('0'),int8), int(iachar('8'),int8) ]
      nlen = 20
      return
    end if
    if (neg) then
      x = -v
    else
      x = v
    end if
    p = 0
    do while (x > 0_int64)
      tmp(p) = int(iachar('0') + int(mod(x, 10_int64)), int8)
      p = p + 1
      x = x / 10_int64
    end do
    nlen = 0
    if (neg) then
      buf(0) = int(iachar('-'), int8)
      nlen = 1
    end if
    do i = p - 1, 0, -1
      buf(nlen) = tmp(i)
      nlen = nlen + 1
    end do
  end subroutine

  subroutine print_v2_line(mod_id, mode_str, prof_str, seed_hex, n_val, status_str, hash_hex, metrics_str)
    character(len=*), intent(in) :: mod_id, mode_str, prof_str, seed_hex, status_str, hash_hex, metrics_str
    integer(int64), intent(in) :: n_val
    write(*,'(A,A,A,A,A,A,A,A,A,I0,A,A,A,A,A,A)') &
      'AIEN_CRUCIBLE v2 mod=', trim(mod_id), &
      ' mode=', trim(mode_str), &
      ' profile=', trim(prof_str), &
      ' seed=', trim(seed_hex), &
      ' n=', n_val, &
      ' status=', trim(status_str), &
      ' hash=', trim(hash_hex), &
      ' metrics=', trim(metrics_str)
  end subroutine

end module mod_common

! ============================================================================
module mod_sha256
  use iso_fortran_env, only: int8, int32, int64
  use mod_common, only: u8_i32, to_i8, rotr32, bytes_to_hex
  implicit none

  integer(int32), parameter :: SH_K(0:63) = [ &
    int(z'428a2f98',int32), int(z'71374491',int32), int(z'b5c0fbcf',int32), int(z'e9b5dba5',int32), &
    int(z'3956c25b',int32), int(z'59f111f1',int32), int(z'923f82a4',int32), int(z'ab1c5ed5',int32), &
    int(z'd807aa98',int32), int(z'12835b01',int32), int(z'243185be',int32), int(z'550c7dc3',int32), &
    int(z'72be5d74',int32), int(z'80deb1fe',int32), int(z'9bdc06a7',int32), int(z'c19bf174',int32), &
    int(z'e49b69c1',int32), int(z'efbe4786',int32), int(z'0fc19dc6',int32), int(z'240ca1cc',int32), &
    int(z'2de92c6f',int32), int(z'4a7484aa',int32), int(z'5cb0a9dc',int32), int(z'76f988da',int32), &
    int(z'983e5152',int32), int(z'a831c66d',int32), int(z'b00327c8',int32), int(z'bf597fc7',int32), &
    int(z'c6e00bf3',int32), int(z'd5a79147',int32), int(z'06ca6351',int32), int(z'14292967',int32), &
    int(z'27b70a85',int32), int(z'2e1b2138',int32), int(z'4d2c6dfc',int32), int(z'53380d13',int32), &
    int(z'650a7354',int32), int(z'766a0abb',int32), int(z'81c2c92e',int32), int(z'92722c85',int32), &
    int(z'a2bfe8a1',int32), int(z'a81a664b',int32), int(z'c24b8b70',int32), int(z'c76c51a3',int32), &
    int(z'd192e819',int32), int(z'd6990624',int32), int(z'f40e3585',int32), int(z'106aa070',int32), &
    int(z'19a4c116',int32), int(z'1e376c08',int32), int(z'2748774c',int32), int(z'34b0bcb5',int32), &
    int(z'391c0cb3',int32), int(z'4ed8aa4a',int32), int(z'5b9cca4f',int32), int(z'682e6ff3',int32), &
    int(z'748f82ee',int32), int(z'78a5636f',int32), int(z'84c87814',int32), int(z'8cc70208',int32), &
    int(z'90befffa',int32), int(z'a4506ceb',int32), int(z'bef9a3f7',int32), int(z'c67178f2',int32) ]

  type :: sha256_ctx
    integer(int32) :: h(0:7)
    integer(int8)  :: buf(0:63)
    integer(int64) :: total_bytes
    integer        :: buflen
  end type

contains

  subroutine sha_compress(h, blk)
    integer(int32), intent(inout) :: h(0:7)
    integer(int8), intent(in) :: blk(0:63)
    integer(int32) :: w(0:63), a, b, c, d, e, f, g, hv, s0, s1, ch, t1, maj, t2
    integer :: i
    do i = 0, 15
      w(i) = ior(ior(shiftl(u8_i32(blk(i*4)), 24), shiftl(u8_i32(blk(i*4+1)), 16)), &
                 ior(shiftl(u8_i32(blk(i*4+2)), 8), u8_i32(blk(i*4+3))))
    end do
    do i = 16, 63
      s0 = ieor(ieor(rotr32(w(i-15), 7), rotr32(w(i-15), 18)), shiftr(w(i-15), 3))
      s1 = ieor(ieor(rotr32(w(i-2), 17), rotr32(w(i-2), 19)), shiftr(w(i-2), 10))
      w(i) = w(i-16) + s0 + w(i-7) + s1
    end do
    a=h(0); b=h(1); c=h(2); d=h(3); e=h(4); f=h(5); g=h(6); hv=h(7)
    do i = 0, 63
      s1 = ieor(ieor(rotr32(e, 6), rotr32(e, 11)), rotr32(e, 25))
      ch = ieor(iand(e, f), iand(not(e), g))
      t1 = hv + s1 + ch + SH_K(i) + w(i)
      s0 = ieor(ieor(rotr32(a, 2), rotr32(a, 13)), rotr32(a, 22))
      maj = ieor(ieor(iand(a, b), iand(a, c)), iand(b, c))
      t2 = s0 + maj
      hv=g; g=f; f=e; e=d+t1; d=c; c=b; b=a; a=t1+t2
    end do
    h(0)=h(0)+a; h(1)=h(1)+b; h(2)=h(2)+c; h(3)=h(3)+d
    h(4)=h(4)+e; h(5)=h(5)+f; h(6)=h(6)+g; h(7)=h(7)+hv
  end subroutine

  subroutine sha_init(ctx)
    type(sha256_ctx), intent(out) :: ctx
    ctx%h = [ int(z'6a09e667',int32), int(z'bb67ae85',int32), int(z'3c6ef372',int32), int(z'a54ff53a',int32), &
              int(z'510e527f',int32), int(z'9b05688c',int32), int(z'1f83d9ab',int32), int(z'5be0cd19',int32) ]
    ctx%buf = 0_int8
    ctx%total_bytes = 0_int64
    ctx%buflen = 0
  end subroutine

  subroutine sha_update(ctx, dat, n)
    type(sha256_ctx), intent(inout) :: ctx
    integer(int8), intent(in) :: dat(0:*)
    integer(int64), intent(in) :: n
    integer(int64) :: pos, take
    integer :: k
    if (n <= 0_int64) return
    ctx%total_bytes = ctx%total_bytes + n
    pos = 0_int64
    if (ctx%buflen > 0) then
      take = min(int(64 - ctx%buflen, int64), n)
      do k = 0, int(take) - 1
        ctx%buf(ctx%buflen + k) = dat(k)
      end do
      ctx%buflen = ctx%buflen + int(take)
      pos = take
      if (ctx%buflen == 64) then
        call sha_compress(ctx%h, ctx%buf)
        ctx%buflen = 0
      end if
    end if
    do while (pos + 64_int64 <= n)
      call sha_compress(ctx%h, dat(pos:pos+63))
      pos = pos + 64_int64
    end do
    if (pos < n) then
      take = n - pos
      do k = 0, int(take) - 1
        ctx%buf(k) = dat(pos + k)
      end do
      ctx%buflen = int(take)
    end if
  end subroutine

  subroutine sha_u8(ctx, v)
    type(sha256_ctx), intent(inout) :: ctx
    integer, intent(in) :: v
    integer(int8) :: b(0:0)
    b(0) = to_i8(v)
    call sha_update(ctx, b, 1_int64)
  end subroutine

  subroutine sha_u32_le(ctx, v)
    type(sha256_ctx), intent(inout) :: ctx
    integer(int32), intent(in) :: v
    integer(int8) :: b(0:3)
    integer :: i
    do i = 0, 3
      b(i) = to_i8(int(iand(shiftr(v, i*8), 255)))
    end do
    call sha_update(ctx, b, 4_int64)
  end subroutine

  subroutine sha_u64_le(ctx, v)
    type(sha256_ctx), intent(inout) :: ctx
    integer(int64), intent(in) :: v
    integer(int8) :: b(0:7)
    integer :: i
    do i = 0, 7
      b(i) = to_i8(int(iand(shiftr(v, i*8), 255_int64)))
    end do
    call sha_update(ctx, b, 8_int64)
  end subroutine

  subroutine sha_char(ctx, s)
    type(sha256_ctx), intent(inout) :: ctx
    character(len=*), intent(in) :: s
    integer(int8) :: b(0:max(len(s)-1,0))
    integer :: i, n
    n = len(s)
    if (n == 0) return
    do i = 1, n
      b(i-1) = to_i8(iachar(s(i:i)))
    end do
    call sha_update(ctx, b, int(n, int64))
  end subroutine

  subroutine sha_len_bytes(ctx, dat, n)
    type(sha256_ctx), intent(inout) :: ctx
    integer(int8), intent(in) :: dat(0:*)
    integer(int64), intent(in) :: n
    call sha_u32_le(ctx, int(n, int32))
    call sha_update(ctx, dat, n)
  end subroutine

  subroutine sha_final(ctx, out)
    type(sha256_ctx), intent(inout) :: ctx
    integer(int8), intent(out) :: out(0:31)
    integer(int64) :: bits
    integer(int8) :: pad(0:127)
    integer :: plen, i
    bits = ctx%total_bytes * 8_int64
    pad = 0_int8
    pad(0) = to_i8(128)
    if (ctx%buflen < 56) then
      plen = 56 - ctx%buflen
    else
      plen = 120 - ctx%buflen
    end if
    do i = 0, 7
      pad(plen + i) = to_i8(int(iand(shiftr(bits, (7 - i) * 8), 255_int64)))
    end do
    call sha_update(ctx, pad, int(plen + 8, int64))
    do i = 0, 7
      out(i*4)   = to_i8(int(iand(shiftr(ctx%h(i), 24), 255)))
      out(i*4+1) = to_i8(int(iand(shiftr(ctx%h(i), 16), 255)))
      out(i*4+2) = to_i8(int(iand(shiftr(ctx%h(i), 8),  255)))
      out(i*4+3) = to_i8(int(iand(ctx%h(i), 255)))
    end do
  end subroutine

  subroutine sha256_oneshot(dat, n, out)
    integer(int8), intent(in) :: dat(0:*)
    integer(int64), intent(in) :: n
    integer(int8), intent(out) :: out(0:31)
    type(sha256_ctx) :: ctx
    call sha_init(ctx)
    call sha_update(ctx, dat, n)
    call sha_final(ctx, out)
  end subroutine

  pure integer(int32) function crc32c_bytes(dat, n)
    integer(int8), intent(in) :: dat(0:*)
    integer(int64), intent(in) :: n
    integer(int32), parameter :: POLY = int(z'82f63b78', int32)
    integer(int32) :: c
    integer(int64) :: i
    integer :: b
    c = int(z'ffffffff', int32)
    do i = 0_int64, n - 1_int64
      c = ieor(c, u8_i32(dat(i)))
      do b = 1, 8
        if (iand(c, 1) /= 0) then
          c = ieor(shiftr(c, 1), POLY)
        else
          c = shiftr(c, 1)
        end if
      end do
    end do
    crc32c_bytes = ieor(c, int(z'ffffffff', int32))
  end function

end module mod_sha256

! ============================================================================
module mod_m01
  use iso_fortran_env, only: int8, int32, int64
  use mod_common
  use mod_sha256
  implicit none

  integer(int64), parameter :: C_OVF = int(z'fffffffffffffff8', int64)
  integer(int64), parameter :: E2M1(0:15) = [ &
    0_int64, 2_int64, 4_int64, 6_int64, 8_int64, 12_int64, 16_int64, 24_int64, &
    0_int64,-2_int64,-4_int64,-6_int64,-8_int64,-12_int64,-16_int64,-24_int64 ]

contains

  pure integer(int64) function get_bits(pay, bp, nb)
    integer(int64), intent(in) :: pay(0:255), bp
    integer, intent(in) :: nb
    integer(int64) :: bi, v
    integer :: sh
    bi = shiftr(bp, 3)
    sh = int(iand(bp, 7_int64))
    v = ior(pay(bi), ior(shiftl(pay(bi+1), 8), shiftl(pay(bi+2), 16)))
    get_bits = iand(shiftr(v, sh), shiftl(1_int64, nb) - 1_int64)
  end function

  pure logical function cmp_k(kh, kl, i, j)
    integer(int64), intent(in) :: kh(0:*), kl(0:*), i, j
    if (kh(i) /= kh(j)) then
      cmp_k = ult64(kh(i), kh(j))
    else
      cmp_k = ult64(kl(i), kl(j))
    end if
  end function

  subroutine sort_128(kh, kl, m)
    integer(int64), intent(inout) :: kh(0:*), kl(0:*)
    integer(int64), intent(in) :: m
    integer(int64) :: q_lo(0:127), q_hi(0:127), sp, lo, hi, mid, ph, pl, i, j, k, th, tl, jm
    if (m <= 1) return
    q_lo(0) = 0; q_hi(0) = m - 1; sp = 1
    do while (sp > 0)
      sp = sp - 1
      lo = q_lo(sp); hi = q_hi(sp)
      do while (lo + 24 < hi)
        mid = shiftr(lo + hi, 1)
        if (cmp_k(kh, kl, mid, lo)) then
          th = kh(lo); tl = kl(lo); kh(lo) = kh(mid); kl(lo) = kl(mid); kh(mid) = th; kl(mid) = tl
        end if
        if (cmp_k(kh, kl, hi, mid)) then
          th = kh(mid); tl = kl(mid); kh(mid) = kh(hi); kl(mid) = kl(hi); kh(hi) = th; kl(hi) = tl
          if (cmp_k(kh, kl, mid, lo)) then
            th = kh(lo); tl = kl(lo); kh(lo) = kh(mid); kl(lo) = kl(mid); kh(mid) = th; kl(mid) = tl
          end if
        end if
        ph = kh(mid); pl = kl(mid); i = lo; j = hi
        do
          do while (ult64(kh(i), ph) .or. (kh(i) == ph .and. ult64(kl(i), pl)))
            i = i + 1
          end do
          do while (ult64(ph, kh(j)) .or. (kh(j) == ph .and. ult64(pl, kl(j))))
            j = j - 1
          end do
          if (i >= j) exit
          th = kh(i); tl = kl(i); kh(i) = kh(j); kl(i) = kl(j); kh(j) = th; kl(j) = tl
          i = i + 1; j = j - 1
        end do
        if (j - lo < hi - j) then
          if (j + 1 < hi) then; q_lo(sp) = j + 1; q_hi(sp) = hi; sp = sp + 1; end if
          hi = j
        else
          if (lo < j) then; q_lo(sp) = lo; q_hi(sp) = j; sp = sp + 1; end if
          lo = j + 1
        end if
      end do
      do k = lo + 1, hi
        th = kh(k); tl = kl(k); j = k
        do while (j > lo)
          jm = j - 1
          if (ult64(th, kh(jm)) .or. (kh(jm) == th .and. ult64(tl, kl(jm)))) then
            kh(j) = kh(jm); kl(j) = kl(jm); j = jm
          else
            exit
          end if
        end do
        kh(j) = th; kl(j) = tl
      end do
    end do
  end subroutine

  pure integer(int64) function run_vm16(kh, kl)
    integer(int64), intent(in) :: kh, kl
    integer(int64) :: op(0:15), im(0:15), x, r0, r1, r2, r3, r4, r5, r6, r7, ip, imm, t
    integer :: i, steps, o, sh
    x = ieor(kh, kl)
    do i = 0, 7
      op(i)   = iand(shiftr(kh, i*8), 15_int64)
      op(i+8) = iand(shiftr(kl, i*8), 15_int64)
      im(i)   = iand(shiftr(x, i*4), 255_int64)
      im(i+8) = im(i)
    end do
    op(15) = 15
    r0 = kh; r1 = kl
    r2 = ieor(r0, 2_int64 * C_GAMMA)
    r3 = ieor(r1, 3_int64 * C_GAMMA)
    r4 = ieor(r2, 4_int64 * C_GAMMA)
    r5 = ieor(r3, 5_int64 * C_GAMMA)
    r6 = ieor(r4, 6_int64 * C_GAMMA)
    r7 = ieor(r5, 7_int64 * C_GAMMA)
    ip = 0
    do steps = 1, 64
      o = int(op(iand(ip, 15_int64)))
      imm = im(iand(ip, 15_int64))
      select case (o)
      case (0); r0 = r0 + r1 + imm; ip = ip + 1
      case (1); r1 = ieor(r1 - r2, imm); ip = ip + 1
      case (2); sh = int(iand(imm, 31_int64)) + 1; t = ieor(r2, r3); r2 = ior(shiftl(t, sh), shiftr(t, 64-sh)); ip = ip + 1
      case (3); sh = int(iand(imm, 31_int64)) + 1; t = r3 + r4; r3 = ior(shiftr(t, sh), shiftl(t, 64-sh)); ip = ip + 1
      case (4); r4 = r4 * ior(r5, 1_int64); ip = ip + 1
      case (5); r5 = ieor(r5, shiftr(r6, int(iand(imm, 7_int64)))) + imm; ip = ip + 1
      case (6); r6 = r6 + iand(r7, 65535_int64) + imm; ip = ip + 1
      case (7); r7 = ieor(r7, r0) + int(leadz(ior(r1, 1_int64)), int64); ip = ip + 1
      case (8); r0 = ieor(r0, r4) + int(trailz(ior(r2, 1_int64)), int64); ip = ip + 1
      case (9); r1 = r1 + ieor(r3, r6); ip = ip + 1
      case (10); t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = ieor(t, imm); ip = ip + 1
      case (11); t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t + imm; ip = ip + 1
      case (12)
        if (ult64(r0, r1)) then; r2 = r2 + imm; else; r2 = ieor(r2, imm); end if
        ip = ip + 1
      case (13); r3 = ieor(r3, shiftr(r3, 17)) * C_M1; ip = ip + 1
      case (14)
        if (iand(r0, 3_int64) /= 0) then; ip = iand(ip + 1 + iand(imm, 3_int64), 15_int64); else; ip = iand(ip + 1, 15_int64); end if
      case default; exit
      end select
    end do
    run_vm16 = ieor(ieor(ieor(r0, r1), ieor(r2, r3)), ieor(ieor(r4, r5), ieor(r6, r7)))
  end function

  subroutine run_m01(base_seed, n_frames, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed, n_frames
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: seed, w0, wv, f, wi, i, j, k, u, cur, cnode, clen
    integer(int64) :: m_valid, f_ovf, f_oob, f_tag, f_cyc, s5_gh, s6_xor
    integer(int64) :: hdr_off, hdr_len, hdr_tag, hdr_end, bp, rans, rpos, rend, s1
    integer(int64) :: flg, nib, q, r4, rice, rlow, sym, db, pv, mv, sc, cls, p, b, eqv, xv, xh, ph, mh, s3
    integer(int64) :: shft, dot, base, pb, j0, j1, a0, a1, qv, pv4, s4, sp, vo, n_blks, idx
    integer(int64) :: peq(0:255), pay(0:255), dec(0:15)
    integer(int64), allocatable :: key_hi(:), key_lo(:), g_next(:), g_stk(:)
    integer(int8), allocatable :: g_state(:)
    integer(int8) :: blk(0:1023), dig(0:31)
    type(sha256_ctx) :: root_ctx
    character(len=64) :: hex_str

    seed = mod_seed(base_seed, 1)
    do i = 0, 255
      peq(i) = sm64_next(seed)
    end do

    allocate(key_hi(0:n_frames-1), key_lo(0:n_frames-1))
    allocate(g_next(0:n_frames-1), g_state(0:n_frames-1), g_stk(0:n_frames-1))

    m_valid = 0; f_ovf = 0; f_oob = 0; f_tag = 0

    do f = 0, n_frames - 1
      w0 = sm64_next(seed)
      do wi = 0, 30
        wv = sm64_next(seed)
        do j = 0, 7
          pay(wi*8 + j) = iand(shiftr(wv, int(j*8)), 255_int64)
        end do
      end do
      hdr_off = iand(w0, 15_int64)
      hdr_len = 64_int64 + iand(shiftr(w0, 4), 127_int64)
      hdr_tag = iand(shiftr(w0, 12), 3_int64)
      if (mod(f, 17_int64) == 3_int64) then
        hdr_off = C_OVF; hdr_len = 24_int64; hdr_tag = 1_int64
      else if (mod(f, 19_int64) == 5_int64) then
        hdr_off = 200_int64; hdr_len = 80_int64; hdr_tag = 2_int64
      else if (mod(f, 23_int64) == 7_int64) then
        hdr_tag = 4_int64 + iand(f, 3_int64)
      end if

#ifdef MUTANT_M01
      ! Deliberately omit Stage 2 u64 overflow check
      hdr_end = hdr_off + hdr_len
      if (hdr_end > 248_int64) then
        f_oob = f_oob + 1; cycle
      end if
#else
      if (ult64(C_ALL1 - hdr_len, hdr_off)) then
        f_ovf = f_ovf + 1; cycle
      end if
      hdr_end = hdr_off + hdr_len
      if (hdr_end > 248_int64) then
        f_oob = f_oob + 1; cycle
      end if
#endif
      if (hdr_tag >= 4_int64) then
        f_tag = f_tag + 1; cycle
      end if

#ifdef MUTANT_M01
      ! Prevent crash on mutated wraparound index while preserving mutant hash divergence
      if (hdr_off > 247_int64 .or. hdr_off < 0_int64) then
        f_ovf = f_ovf + 0; hdr_off = 0_int64; hdr_len = 64_int64; hdr_end = 64_int64
      end if
#endif

      bp = hdr_off * 8_int64 + iand(f, 7_int64)
      rans = ior(65536_int64, ior(pay(hdr_off), shiftl(pay(hdr_off+1), 8)))
      rpos = hdr_off + 2_int64
      rend = hdr_end
      s1 = hdr_tag
      do i = 0, 15
        flg = get_bits(pay, bp, 1); bp = bp + 1
        nib = get_bits(pay, bp, 4); bp = bp + 4
        q = int(trailz(ior(nib, 16_int64)), int64)
        r4 = get_bits(pay, bp, 4); bp = bp + 4
        rice = ior(shiftl(q, 4), r4)
        rlow = iand(rans, 4095_int64)
        sym = shiftr(rlow, 8)
        rans = 256_int64 * shiftr(rans, 12) + (rlow - shiftl(sym, 8))
        do while (rans < 65536_int64)
          if (rpos >= rend) rpos = hdr_off
          rans = ior(shiftl(rans, 8), pay(rpos))
          rpos = rpos + 1
        end do
        db = iand(ieor(ieor(rice, shiftl(sym, 4)), flg * 90_int64), 255_int64)
        dec(i) = db
        s1 = ieor(ieor(s1 * 1315423911_int64, db), iand(rans, 255_int64))
      end do

      pv = C_ALL1; mv = 0; sc = 64; cls = 0
      do p = hdr_off, rend - 1
        b = pay(p)
        eqv = peq(b)
        xv = ior(eqv, mv)
        xh = ior(ieor(iand(eqv, pv) + pv, pv), eqv)
        ph = ior(mv, not(ior(xh, pv)))
        mh = iand(pv, xh)
        if (iand(shiftr(ph, 63), 1_int64) /= 0) then
          sc = sc + 1
        else if (iand(shiftr(mh, 63), 1_int64) /= 0) then
          sc = sc - 1
        end if
        ph = ior(shiftl(ph, 1), 1_int64)
        mh = shiftl(mh, 1)
        pv = ior(mh, not(ior(xv, ph)))
        mv = iand(ph, xv)
        cls = ieor(ieor(ieor(shiftl(cls, 5), cls), b), shiftr(b, 4))
      end do
      s3 = ieor(ieor(ieor(pv, mv), sc * C_GAMMA), cls)

      shft = iand(pay(hdr_off), 7_int64)
      dot = 0
      base = hdr_off + 2_int64
      do i = 0, 15
        pb = pay(base + i)
        j0 = i * 2_int64; j1 = j0 + 1_int64
        a0 = ieor(dec(iand(j0, 15_int64)), iand(j0 * 17_int64, 255_int64)) - 128_int64
        a1 = ieor(dec(iand(j1, 15_int64)), iand(j1 * 17_int64, 255_int64)) - 128_int64
        dot = dot + shiftl(E2M1(iand(pb, 15_int64)), int(shft)) * a0 &
                  + shiftl(E2M1(shiftr(pb, 4)), int(shft)) * a1
      end do
      qv = iand(ieor(dot, s1), 65535_int64)
      pv4 = iand(ieor(s3, hdr_len), 65535_int64)
      do i = 1, 4
        pv4 = pv4 - shiftr(qv, 2)
        qv = qv + shiftr(pv4, 1) + iand(dot, 63_int64)
      end do
      s4 = ieor(ieor(dot, qv * C_M1), pv4 * C_M2)
      key_hi(m_valid) = ieor(s1, s3)
      key_lo(m_valid) = ieor(s4, ior(shiftl(f, 32), hdr_len))
      m_valid = m_valid + 1
    end do

    f_cyc = 0; s5_gh = 0
    if (m_valid > 0) then
      g_state = 0_int8
      do k = 0, m_valid - 1
        g_next(k) = urem64(ieor(key_hi(k), key_lo(k)), m_valid)
      end do
      do u = 0, m_valid - 1
        if (g_state(u) == 0_int8) then
          sp = 0; cur = u
          do while (g_state(cur) == 0_int8)
            g_state(cur) = 1_int8
            g_stk(sp) = cur; sp = sp + 1
            cur = g_next(cur)
          end do
          if (g_state(cur) == 1_int8) then
            cnode = cur; clen = 0
            do
              clen = clen + 1
              s5_gh = s5_gh + cnode * C_GAMMA
              cnode = g_next(cnode)
              if (cnode == cur) exit
            end do
            f_cyc = f_cyc + clen
          end if
          do while (sp > 0)
            sp = sp - 1
            g_state(g_stk(sp)) = 2_int8
          end do
        end if
      end do
      call sort_128(key_hi, key_lo, m_valid)
    end if

    s6_xor = 0
    do k = 0, m_valid - 1
      vo = run_vm16(key_hi(k), key_lo(k))
      key_lo(k) = ieor(key_lo(k), vo)
      s6_xor = ieor(s6_xor, vo)
    end do

    call sha_init(root_ctx)
    call sha_u64_le(root_ctx, n_frames)
    call sha_u64_le(root_ctx, m_valid)
    call sha_u64_le(root_ctx, f_ovf)
    call sha_u64_le(root_ctx, f_oob)
    call sha_u64_le(root_ctx, f_tag)
    call sha_u64_le(root_ctx, f_cyc)
    call sha_u64_le(root_ctx, s5_gh)
    call sha_u64_le(root_ctx, s6_xor)

    n_blks = (m_valid + 63_int64) / 64_int64
    do b = 0, n_blks - 1
      base = b * 64_int64
      do j = 0, 63
        idx = base + j
        if (idx < m_valid) then
          call put_u64_le_bytes(blk, j*16_int64, key_hi(idx))
          call put_u64_le_bytes(blk, j*16_int64 + 8_int64, key_lo(idx))
        else
          blk(j*16:j*16+15) = 0_int8
        end if
      end do
      call sha256_oneshot(blk, 1024_int64, dig)
      call sha_update(root_ctx, dig, 32_int64)
    end do
    call sha_final(root_ctx, out_hash)
    call bytes_to_hex(out_hash, 32, hex_str)

#ifdef MUTANT_M01
    status_str = 'DISQUALIFIED_OVF'
#else
    status_str = 'EXACT'
#endif
    write(metrics_str, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,A)') &
      'valid=', m_valid, ',ovf=', f_ovf, ',oob=', f_oob, ',tag=', f_tag, ',cyc=', f_cyc, ',v1_root=', hex_str
  end subroutine

end module mod_m01

! ============================================================================
module mod_m02
  use iso_fortran_env, only: int8, int32, int64
  use mod_common
  use mod_sha256
  implicit none

  ! Simple arena-based JSON AST (depth <= 64, small per-doc size)
  integer, parameter :: JT_NULL = 0, JT_BOOL = 1, JT_INT = 2, JT_STR = 3, JT_ARR = 4, JT_OBJ = 5

  type :: str_buf
    integer(int8), allocatable :: b(:)
    integer :: len = 0
  end type

  type :: jnode
    integer :: kind = JT_NULL
    logical :: bval = .false.
    integer(int64) :: ival = 0_int64
    integer :: s_off = 0, s_len = 0
    integer :: child_start = 0, child_cnt = 0
  end type

  type :: jkv
    integer :: k_off = 0, k_len = 0
    integer :: val_idx = 0
  end type

  type :: json_doc
    type(jnode), allocatable :: nodes(:)
    integer :: n_nodes = 0
    type(jkv), allocatable :: kvs(:)
    integer :: n_kvs = 0
    integer, allocatable :: elems(:)
    integer :: n_elems = 0
    integer(int8), allocatable :: strs(:)
    integer :: s_pos = 0
    ! parser state
    integer :: pos = 0, dlen = 0, root = -1
    logical :: ok = .true.
  end type

contains

  subroutine sb_init(sb, cap)
    type(str_buf), intent(out) :: sb
    integer, intent(in) :: cap
    allocate(sb%b(0:cap-1))
    sb%len = 0
  end subroutine

  subroutine sb_grow(sb, need)
    type(str_buf), intent(inout) :: sb
    integer, intent(in) :: need
    integer(int8), allocatable :: nb(:)
    integer :: new_cap
    if (sb%len + need <= size(sb%b)) return
    new_cap = size(sb%b)
    do while (new_cap < sb%len + need)
      new_cap = new_cap * 2
    end do
    allocate(nb(0:new_cap-1))
    if (sb%len > 0) nb(0:sb%len-1) = sb%b(0:sb%len-1)
    call move_alloc(nb, sb%b)
  end subroutine

  subroutine sb_byte(sb, v)
    type(str_buf), intent(inout) :: sb
    integer, intent(in) :: v
    call sb_grow(sb, 1)
    sb%b(sb%len) = to_i8(v)
    sb%len = sb%len + 1
  end subroutine

  subroutine sb_str(sb, s)
    type(str_buf), intent(inout) :: sb
    character(len=*), intent(in) :: s
    integer :: i, n
    n = len(s)
    call sb_grow(sb, n)
    do i = 1, n
      sb%b(sb%len) = to_i8(iachar(s(i:i)))
      sb%len = sb%len + 1
    end do
  end subroutine

  subroutine sb_i64(sb, v)
    type(str_buf), intent(inout) :: sb
    integer(int64), intent(in) :: v
    integer(int8) :: tmp(0:23)
    integer :: n, i
    call fmt_i64(v, tmp, n)
    call sb_grow(sb, n)
    do i = 0, n - 1
      sb%b(sb%len) = tmp(i)
      sb%len = sb%len + 1
    end do
  end subroutine

  pure logical function validate_utf8(buf, n)
    integer(int8), intent(in) :: buf(0:*)
    integer, intent(in) :: n
    integer :: i, b0, b1, b2, b3, cp
    validate_utf8 = .false.
    i = 0
    do while (i < n)
      b0 = u8_i32(buf(i))
      if (b0 < 128) then
        i = i + 1
      else if (b0 >= 194 .and. b0 <= 223) then
        if (i + 1 >= n) return
        b1 = u8_i32(buf(i+1))
        if (b1 < 128 .or. b1 > 191) return
        i = i + 2
      else if (b0 >= 224 .and. b0 <= 239) then
        if (i + 2 >= n) return
        b1 = u8_i32(buf(i+1)); b2 = u8_i32(buf(i+2))
        if (b1 < 128 .or. b1 > 191 .or. b2 < 128 .or. b2 > 191) return
        cp = ior(shiftl(iand(b0, 15), 12), ior(shiftl(iand(b1, 63), 6), iand(b2, 63)))
        if (cp < 2048) return
        if (cp >= 55296 .and. cp <= 57343) return
        i = i + 3
      else if (b0 >= 240 .and. b0 <= 244) then
        if (i + 3 >= n) return
        b1 = u8_i32(buf(i+1)); b2 = u8_i32(buf(i+2)); b3 = u8_i32(buf(i+3))
        if (b1 < 128 .or. b1 > 191 .or. b2 < 128 .or. b2 > 191 .or. b3 < 128 .or. b3 > 191) return
        cp = ior(ior(shiftl(iand(b0, 7), 18), shiftl(iand(b1, 63), 12)), &
                 ior(shiftl(iand(b2, 63), 6), iand(b3, 63)))
        if (cp < 65536 .or. cp > 1114111) return
        i = i + 4
      else
        return
      end if
    end do
    validate_utf8 = .true.
  end function

  subroutine jd_reset(doc, dlen)
    type(json_doc), intent(inout) :: doc
    integer, intent(in) :: dlen
    if (.not. allocated(doc%nodes)) then
      allocate(doc%nodes(0:1023), doc%kvs(0:1023), doc%elems(0:1023), doc%strs(0:4095))
    end if
    doc%n_nodes = 0; doc%n_kvs = 0; doc%n_elems = 0; doc%s_pos = 0
    doc%pos = 0; doc%dlen = dlen; doc%ok = .true.
  end subroutine

  integer function jd_add_node(doc)
    type(json_doc), intent(inout) :: doc
    type(jnode), allocatable :: tmp(:)
    if (doc%n_nodes >= size(doc%nodes)) then
      allocate(tmp(0:size(doc%nodes)*2 - 1))
      tmp(0:doc%n_nodes-1) = doc%nodes(0:doc%n_nodes-1)
      call move_alloc(tmp, doc%nodes)
    end if
    jd_add_node = doc%n_nodes
    doc%n_nodes = doc%n_nodes + 1
  end function

  subroutine jd_push_utf8(doc, cp)
    type(json_doc), intent(inout) :: doc
    integer, intent(in) :: cp
    integer(int8), allocatable :: tmp(:)
    if (doc%s_pos + 4 >= size(doc%strs)) then
      allocate(tmp(0:size(doc%strs)*2 - 1))
      tmp(0:doc%s_pos-1) = doc%strs(0:doc%s_pos-1)
      call move_alloc(tmp, doc%strs)
    end if
    if (cp < 128) then
      doc%strs(doc%s_pos) = to_i8(cp); doc%s_pos = doc%s_pos + 1
    else if (cp < 2048) then
      doc%strs(doc%s_pos)   = to_i8(ior(192, shiftr(cp, 6)))
      doc%strs(doc%s_pos+1) = to_i8(ior(128, iand(cp, 63)))
      doc%s_pos = doc%s_pos + 2
    else if (cp < 65536) then
      doc%strs(doc%s_pos)   = to_i8(ior(224, shiftr(cp, 12)))
      doc%strs(doc%s_pos+1) = to_i8(ior(128, iand(shiftr(cp, 6), 63)))
      doc%strs(doc%s_pos+2) = to_i8(ior(128, iand(cp, 63)))
      doc%s_pos = doc%s_pos + 3
    else
      doc%strs(doc%s_pos)   = to_i8(ior(240, shiftr(cp, 18)))
      doc%strs(doc%s_pos+1) = to_i8(ior(128, iand(shiftr(cp, 12), 63)))
      doc%strs(doc%s_pos+2) = to_i8(ior(128, iand(shiftr(cp, 6), 63)))
      doc%strs(doc%s_pos+3) = to_i8(ior(128, iand(cp, 63)))
      doc%s_pos = doc%s_pos + 4
    end if
  end subroutine

  subroutine jd_skip_ws(doc, buf)
    type(json_doc), intent(inout) :: doc
    integer(int8), intent(in) :: buf(0:*)
    integer :: b
    do while (doc%pos < doc%dlen)
      b = u8_i32(buf(doc%pos))
      if (b == 32 .or. b == 9 .or. b == 10 .or. b == 13) then
        doc%pos = doc%pos + 1
      else
        exit
      end if
    end do
  end subroutine

  integer function parse_hex4(buf, pos, dlen, ok)
    integer(int8), intent(in) :: buf(0:*)
    integer, intent(in) :: pos, dlen
    logical, intent(out) :: ok
    integer :: i, b, d, v
    ok = .false.; parse_hex4 = 0
    if (pos + 4 > dlen) return
    v = 0
    do i = 0, 3
      b = u8_i32(buf(pos + i))
      if (b >= iachar('0') .and. b <= iachar('9')) then
        d = b - iachar('0')
      else if (b >= iachar('a') .and. b <= iachar('f')) then
        d = b - iachar('a') + 10
      else if (b >= iachar('A') .and. b <= iachar('F')) then
        d = b - iachar('A') + 10
      else
        return
      end if
      v = ior(shiftl(v, 4), d)
    end do
    parse_hex4 = v
    ok = .true.
  end function

  subroutine jd_parse_str(doc, buf, s_off, s_len)
    type(json_doc), intent(inout) :: doc
    integer(int8), intent(in) :: buf(0:*)
    integer, intent(out) :: s_off, s_len
    integer :: b, esc, u1, u2, cp
    logical :: hok
    s_off = doc%s_pos; s_len = 0
    if (doc%pos >= doc%dlen .or. u8_i32(buf(doc%pos)) /= iachar('"')) then
      doc%ok = .false.; return
    end if
    doc%pos = doc%pos + 1
    do while (doc%pos < doc%dlen)
      b = u8_i32(buf(doc%pos)); doc%pos = doc%pos + 1
      if (b == iachar('"')) then
        s_len = doc%s_pos - s_off
        return
      else if (b < 32) then
        doc%ok = .false.; return
      else if (b == iachar('\')) then
        if (doc%pos >= doc%dlen) then; doc%ok = .false.; return; end if
        esc = u8_i32(buf(doc%pos)); doc%pos = doc%pos + 1
        select case (esc)
        case (iachar('"'));  call jd_push_utf8(doc, 34)
        case (iachar('\'));  call jd_push_utf8(doc, 92)
        case (iachar('/'));  call jd_push_utf8(doc, 47)
        case (iachar('b'));  call jd_push_utf8(doc, 8)
        case (iachar('f'));  call jd_push_utf8(doc, 12)
        case (iachar('n'));  call jd_push_utf8(doc, 10)
        case (iachar('r'));  call jd_push_utf8(doc, 13)
        case (iachar('t'));  call jd_push_utf8(doc, 9)
        case (iachar('u'))
          u1 = parse_hex4(buf, doc%pos, doc%dlen, hok)
          if (.not. hok) then; doc%ok = .false.; return; end if
          doc%pos = doc%pos + 4
          if (u1 >= 55296 .and. u1 <= 56319) then
#ifdef MUTANT_M02
            if (doc%pos + 2 <= doc%dlen .and. u8_i32(buf(doc%pos)) == 92 .and. u8_i32(buf(doc%pos+1)) == iachar('u')) then
              u2 = parse_hex4(buf, doc%pos + 2, doc%dlen, hok)
              if (hok .and. u2 >= 56320 .and. u2 <= 57343) then
                doc%pos = doc%pos + 6
                cp = 65536 + shiftl(u1 - 55296, 10) + (u2 - 56320)
                call jd_push_utf8(doc, cp)
              else
                call jd_push_utf8(doc, u1)
              end if
            else
              call jd_push_utf8(doc, u1)
            end if
#else
            if (doc%pos + 2 > doc%dlen) then; doc%ok = .false.; return; end if
            if (u8_i32(buf(doc%pos)) /= 92 .or. u8_i32(buf(doc%pos+1)) /= iachar('u')) then
              doc%ok = .false.; return
            end if
            doc%pos = doc%pos + 2
            u2 = parse_hex4(buf, doc%pos, doc%dlen, hok)
            if (.not. hok .or. u2 < 56320 .or. u2 > 57343) then
              doc%ok = .false.; return
            end if
            doc%pos = doc%pos + 4
            cp = 65536 + shiftl(u1 - 55296, 10) + (u2 - 56320)
            call jd_push_utf8(doc, cp)
#endif
          else if (u1 >= 56320 .and. u1 <= 57343) then
#ifdef MUTANT_M02
            call jd_push_utf8(doc, u1)
#else
            doc%ok = .false.; return
#endif
          else
            call jd_push_utf8(doc, u1)
          end if
        case default
          doc%ok = .false.; return
        end select
      else
        if (doc%s_pos + 1 >= size(doc%strs)) then
          block
            integer(int8), allocatable :: stmp(:)
            allocate(stmp(0:size(doc%strs)*2 - 1))
            stmp(0:doc%s_pos-1) = doc%strs(0:doc%s_pos-1)
            call move_alloc(stmp, doc%strs)
          end block
        end if
        doc%strs(doc%s_pos) = to_i8(b); doc%s_pos = doc%s_pos + 1
      end if
    end do
    doc%ok = .false.
  end subroutine

  recursive integer function jd_parse_val(doc, buf, depth) result(idx)
    type(json_doc), intent(inout) :: doc
    integer(int8), intent(in) :: buf(0:*)
    integer, intent(in) :: depth
    integer :: b, s_off, s_len, k_off, k_len, vidx, cnt, i, c_start
    integer :: local_elems(0:63)
    type(jkv) :: local_kvs(0:31)
    integer, allocatable :: etmp(:)
    type(jkv), allocatable :: ktmp(:)
    integer(int64) :: num
    logical :: neg

    idx = -1
    if (.not. doc%ok) return
    call jd_skip_ws(doc, buf)
    if (doc%pos >= doc%dlen) then; doc%ok = .false.; return; end if
    b = u8_i32(buf(doc%pos))

    if (b == iachar('{')) then
      if (depth + 1 > 64) then; doc%ok = .false.; return; end if
      doc%pos = doc%pos + 1
      call jd_skip_ws(doc, buf)
      cnt = 0
      if (doc%pos < doc%dlen .and. u8_i32(buf(doc%pos)) == iachar('}')) then
        doc%pos = doc%pos + 1
      else
        do
          call jd_skip_ws(doc, buf)
          call jd_parse_str(doc, buf, k_off, k_len)
          if (.not. doc%ok) return
          call jd_skip_ws(doc, buf)
          if (doc%pos >= doc%dlen .or. u8_i32(buf(doc%pos)) /= iachar(':')) then
            doc%ok = .false.; return
          end if
          doc%pos = doc%pos + 1
          vidx = jd_parse_val(doc, buf, depth + 1)
          if (.not. doc%ok) return
          if (cnt >= 32) then; doc%ok = .false.; return; end if
          local_kvs(cnt)%k_off = k_off; local_kvs(cnt)%k_len = k_len; local_kvs(cnt)%val_idx = vidx
          cnt = cnt + 1
          call jd_skip_ws(doc, buf)
          if (doc%pos >= doc%dlen) then; doc%ok = .false.; return; end if
          b = u8_i32(buf(doc%pos))
          if (b == iachar(',')) then
            doc%pos = doc%pos + 1
            call jd_skip_ws(doc, buf)
            if (doc%pos < doc%dlen .and. u8_i32(buf(doc%pos)) == iachar('}')) then
              doc%ok = .false.; return
            end if
          else if (b == iachar('}')) then
            doc%pos = doc%pos + 1; exit
          else
            doc%ok = .false.; return
          end if
        end do
      end if
      c_start = doc%n_kvs
      if (doc%n_kvs + cnt > size(doc%kvs)) then
        allocate(ktmp(0:max(size(doc%kvs)*2, doc%n_kvs + cnt) - 1))
        if (doc%n_kvs > 0) ktmp(0:doc%n_kvs-1) = doc%kvs(0:doc%n_kvs-1)
        call move_alloc(ktmp, doc%kvs)
      end if
      do i = 0, cnt - 1
        doc%kvs(c_start + i) = local_kvs(i)
      end do
      doc%n_kvs = doc%n_kvs + cnt
      idx = jd_add_node(doc)
      doc%nodes(idx)%kind = JT_OBJ
      doc%nodes(idx)%child_start = c_start
      doc%nodes(idx)%child_cnt = cnt
    else if (b == iachar('[')) then
      if (depth + 1 > 64) then; doc%ok = .false.; return; end if
      doc%pos = doc%pos + 1
      call jd_skip_ws(doc, buf)
      cnt = 0
      if (doc%pos < doc%dlen .and. u8_i32(buf(doc%pos)) == iachar(']')) then
        doc%pos = doc%pos + 1
      else
        do
          vidx = jd_parse_val(doc, buf, depth + 1)
          if (.not. doc%ok) return
          if (cnt >= 64) then; doc%ok = .false.; return; end if
          local_elems(cnt) = vidx; cnt = cnt + 1
          call jd_skip_ws(doc, buf)
          if (doc%pos >= doc%dlen) then; doc%ok = .false.; return; end if
          b = u8_i32(buf(doc%pos))
          if (b == iachar(',')) then
            doc%pos = doc%pos + 1
            call jd_skip_ws(doc, buf)
            if (doc%pos < doc%dlen .and. u8_i32(buf(doc%pos)) == iachar(']')) then
              doc%ok = .false.; return
            end if
          else if (b == iachar(']')) then
            doc%pos = doc%pos + 1; exit
          else
            doc%ok = .false.; return
          end if
        end do
      end if
      c_start = doc%n_elems
      if (doc%n_elems + cnt > size(doc%elems)) then
        allocate(etmp(0:max(size(doc%elems)*2, doc%n_elems + cnt) - 1))
        if (doc%n_elems > 0) etmp(0:doc%n_elems-1) = doc%elems(0:doc%n_elems-1)
        call move_alloc(etmp, doc%elems)
      end if
      do i = 0, cnt - 1
        doc%elems(c_start + i) = local_elems(i)
      end do
      doc%n_elems = doc%n_elems + cnt
      idx = jd_add_node(doc)
      doc%nodes(idx)%kind = JT_ARR
      doc%nodes(idx)%child_start = c_start
      doc%nodes(idx)%child_cnt = cnt
    else if (b == iachar('"')) then
      call jd_parse_str(doc, buf, s_off, s_len)
      if (.not. doc%ok) return
      idx = jd_add_node(doc)
      doc%nodes(idx)%kind = JT_STR
      doc%nodes(idx)%s_off = s_off; doc%nodes(idx)%s_len = s_len
    else if (b == iachar('t')) then
      if (doc%pos + 4 <= doc%dlen .and. u8_i32(buf(doc%pos+1)) == iachar('r') .and. &
          u8_i32(buf(doc%pos+2)) == iachar('u') .and. u8_i32(buf(doc%pos+3)) == iachar('e')) then
        doc%pos = doc%pos + 4
        idx = jd_add_node(doc); doc%nodes(idx)%kind = JT_BOOL; doc%nodes(idx)%bval = .true.
      else
        doc%ok = .false.
      end if
    else if (b == iachar('f')) then
      if (doc%pos + 5 <= doc%dlen .and. u8_i32(buf(doc%pos+1)) == iachar('a') .and. &
          u8_i32(buf(doc%pos+2)) == iachar('l') .and. u8_i32(buf(doc%pos+3)) == iachar('s') .and. &
          u8_i32(buf(doc%pos+4)) == iachar('e')) then
        doc%pos = doc%pos + 5
        idx = jd_add_node(doc); doc%nodes(idx)%kind = JT_BOOL; doc%nodes(idx)%bval = .false.
      else
        doc%ok = .false.
      end if
    else if (b == iachar('n')) then
      if (doc%pos + 4 <= doc%dlen .and. u8_i32(buf(doc%pos+1)) == iachar('u') .and. &
          u8_i32(buf(doc%pos+2)) == iachar('l') .and. u8_i32(buf(doc%pos+3)) == iachar('l')) then
        doc%pos = doc%pos + 4
        idx = jd_add_node(doc); doc%nodes(idx)%kind = JT_NULL
      else
        doc%ok = .false.
      end if
    else if (b == iachar('-') .or. (b >= iachar('0') .and. b <= iachar('9'))) then
      neg = .false.
      if (b == iachar('-')) then
        neg = .true.; doc%pos = doc%pos + 1
        if (doc%pos >= doc%dlen) then; doc%ok = .false.; return; end if
      end if
      b = u8_i32(buf(doc%pos))
      if (b == iachar('0')) then
        doc%pos = doc%pos + 1
        if (doc%pos < doc%dlen) then
          if (u8_i32(buf(doc%pos)) >= iachar('0') .and. u8_i32(buf(doc%pos)) <= iachar('9')) then
            doc%ok = .false.; return
          end if
        end if
        num = 0_int64
      else if (b >= iachar('1') .and. b <= iachar('9')) then
        num = 0_int64
        do while (doc%pos < doc%dlen)
          b = u8_i32(buf(doc%pos))
          if (b >= iachar('0') .and. b <= iachar('9')) then
            num = num * 10_int64 + int(b - iachar('0'), int64)
            doc%pos = doc%pos + 1
          else
            exit
          end if
        end do
      else
        doc%ok = .false.; return
      end if
      if (neg) num = -num
      idx = jd_add_node(doc); doc%nodes(idx)%kind = JT_INT; doc%nodes(idx)%ival = num
    else
      doc%ok = .false.
    end if
  end function

  logical function jd_parse(doc, buf, dlen)
    type(json_doc), intent(inout) :: doc
    integer(int8), intent(in) :: buf(0:*)
    integer, intent(in) :: dlen
    integer :: root
    jd_parse = .false.
#ifndef MUTANT_M02
    if (.not. validate_utf8(buf, dlen)) return
#endif
    call jd_reset(doc, dlen)
    root = jd_parse_val(doc, buf, 0)
    doc%root = root
    if (.not. doc%ok .or. root < 0) return
    call jd_skip_ws(doc, buf)
    if (doc%pos /= dlen) return
    jd_parse = .true.
  end function

  pure logical function kv_lt(doc, a, b)
    type(json_doc), intent(in) :: doc
    type(jkv), intent(in) :: a, b
    integer :: i, m, ba, bb
    m = min(a%k_len, b%k_len)
    do i = 0, m - 1
      ba = u8_i32(doc%strs(a%k_off + i))
      bb = u8_i32(doc%strs(b%k_off + i))
      if (ba /= bb) then
        kv_lt = (ba < bb)
        return
      end if
    end do
    kv_lt = (a%k_len < b%k_len)
  end function

  recursive subroutine jd_hash_node(doc, idx, ctx)
    type(json_doc), intent(in) :: doc
    integer, intent(in) :: idx
    type(sha256_ctx), intent(inout) :: ctx
    integer :: i, j, cnt, cs
    integer, allocatable :: ord(:)
    integer :: tmp
    select case (doc%nodes(idx)%kind)
    case (JT_NULL)
      call sha_u8(ctx, 0)
    case (JT_BOOL)
      call sha_u8(ctx, 1)
      if (doc%nodes(idx)%bval) then; call sha_u8(ctx, 1); else; call sha_u8(ctx, 0); end if
    case (JT_INT)
      call sha_u8(ctx, 2)
      call sha_u64_le(ctx, doc%nodes(idx)%ival)
    case (JT_STR)
      call sha_u8(ctx, 3)
      call sha_u32_le(ctx, int(doc%nodes(idx)%s_len, int32))
      if (doc%nodes(idx)%s_len > 0) then
        call sha_update(ctx, doc%strs(doc%nodes(idx)%s_off), int(doc%nodes(idx)%s_len, int64))
      end if
    case (JT_ARR)
      cnt = doc%nodes(idx)%child_cnt; cs = doc%nodes(idx)%child_start
      call sha_u8(ctx, 4)
      call sha_u32_le(ctx, int(cnt, int32))
      do i = 0, cnt - 1
        call jd_hash_node(doc, doc%elems(cs + i), ctx)
      end do
    case (JT_OBJ)
      cnt = doc%nodes(idx)%child_cnt; cs = doc%nodes(idx)%child_start
      call sha_u8(ctx, 5)
      call sha_u32_le(ctx, int(cnt, int32))
      allocate(ord(0:max(cnt-1, 0)))
      do i = 0, cnt - 1
        ord(i) = cs + i
      end do
      do i = 1, cnt - 1
        tmp = ord(i); j = i
        do while (j > 0)
          if (kv_lt(doc, doc%kvs(tmp), doc%kvs(ord(j-1)))) then
            ord(j) = ord(j-1); j = j - 1
          else
            exit
          end if
        end do
        ord(j) = tmp
      end do
      do i = 0, cnt - 1
        call sha_u8(ctx, 3)
        call sha_u32_le(ctx, int(doc%kvs(ord(i))%k_len, int32))
        if (doc%kvs(ord(i))%k_len > 0) then
          call sha_update(ctx, doc%strs(doc%kvs(ord(i))%k_off), int(doc%kvs(ord(i))%k_len, int64))
        end if
        call jd_hash_node(doc, doc%kvs(ord(i))%val_idx, ctx)
      end do
    end select
  end subroutine

  pure logical function bytes_lt(b1, n1, b2, n2)
    integer(int8), intent(in) :: b1(0:*), b2(0:*)
    integer, intent(in) :: n1, n2
    integer :: i, m, x, y
    m = min(n1, n2)
    do i = 0, m - 1
      x = u8_i32(b1(i)); y = u8_i32(b2(i))
      if (x /= y) then; bytes_lt = (x < y); return; end if
    end do
    bytes_lt = (n1 < n2)
  end function

  subroutine parse_and_hash_http(buf, n, ctx, ok)
    integer(int8), intent(in) :: buf(0:*)
    integer, intent(in) :: n
    type(sha256_ctx), intent(inout) :: ctx
    logical, intent(out) :: ok
    integer :: pos, le, sp1, sp2, col, i, j, nh, vs, ve, cl_prev, cl_cur
    logical :: has_cl
    integer :: m_s, m_e, t_s, t_e, v_s, v_e
    integer(int8) :: hname(0:15, 0:63), hval(0:15, 0:127)
    integer :: hnlen(0:15), hvlen(0:15), ord(0:15), tmp, b
    ok = .false.
    ! Request line ending in \r\n
    le = -1
    do i = 0, n - 1
      if (u8_i32(buf(i)) == 10) then
        if (i == 0 .or. u8_i32(buf(i-1)) /= 13) return
        le = i - 1; exit
      end if
    end do
    if (le < 0) return
    sp1 = -1; sp2 = -1
    do i = 0, le - 1
      if (u8_i32(buf(i)) == 32) then
        if (sp1 < 0) then; sp1 = i; else if (sp2 < 0) then; sp2 = i; else; return; end if
      end if
    end do
    if (sp1 <= 0 .or. sp2 <= sp1 + 1 .or. sp2 >= le - 1) return
    m_s = 0; m_e = sp1
    t_s = sp1 + 1; t_e = sp2
    v_s = sp2 + 1; v_e = le
    pos = le + 2
    nh = 0; has_cl = .false.; cl_prev = 0
    do
      if (pos + 1 >= n) return
      if (u8_i32(buf(pos)) == 13 .and. u8_i32(buf(pos+1)) == 10) then
        pos = pos + 2; exit
      end if
      le = -1
      do i = pos, n - 1
        if (u8_i32(buf(i)) == 10) then
          if (i == pos .or. u8_i32(buf(i-1)) /= 13) return
          le = i - 1; exit
        end if
      end do
      if (le < 0) return
      col = -1
      do i = pos, le - 1
        if (u8_i32(buf(i)) == iachar(':')) then; col = i; exit; end if
      end do
      if (col <= pos .or. nh >= 16) return
      ! validate header name (no spaces/tabs/ctl) and lowercase
      hnlen(nh) = 0
      do i = pos, col - 1
        b = u8_i32(buf(i))
        if (b <= 32 .or. b >= 127) return
        if (b >= iachar('A') .and. b <= iachar('Z')) b = b + 32
        hname(nh, hnlen(nh)) = to_i8(b); hnlen(nh) = hnlen(nh) + 1
      end do
      ! trim SP/HTAB from value
      vs = col + 1; ve = le
      do while (vs < ve .and. (u8_i32(buf(vs)) == 32 .or. u8_i32(buf(vs)) == 9))
        vs = vs + 1
      end do
      do while (ve > vs .and. (u8_i32(buf(ve-1)) == 32 .or. u8_i32(buf(ve-1)) == 9))
        ve = ve - 1
      end do
      hvlen(nh) = ve - vs
      do i = 0, hvlen(nh) - 1
        hval(nh, i) = buf(vs + i)
      end do
      ! Check duplicate differing content-length
      if (hnlen(nh) == 14) then
        if (u8_i32(hname(nh,0))==iachar('c') .and. u8_i32(hname(nh,1))==iachar('o') .and. &
            u8_i32(hname(nh,2))==iachar('n') .and. u8_i32(hname(nh,3))==iachar('t') .and. &
            u8_i32(hname(nh,7))==iachar('-') .and. u8_i32(hname(nh,8))==iachar('l')) then
          cl_cur = 0
          do i = 0, hvlen(nh) - 1
            b = u8_i32(hval(nh, i))
            if (b < iachar('0') .or. b > iachar('9')) return
            cl_cur = cl_cur * 10 + (b - iachar('0'))
          end do
          if (has_cl .and. cl_cur /= cl_prev) return
          has_cl = .true.; cl_prev = cl_cur
        end if
      end if
      nh = nh + 1
      pos = le + 2
    end do
    if (pos /= n) return
    ! Sort headers by (name, value)
    do i = 0, nh - 1; ord(i) = i; end do
    do i = 1, nh - 1
      tmp = ord(i); j = i
      do while (j > 0)
        if (bytes_lt(hname(tmp, 0:hnlen(tmp)-1), hnlen(tmp), hname(ord(j-1), 0:hnlen(ord(j-1))-1), hnlen(ord(j-1)))) then
          ord(j) = ord(j-1); j = j - 1
        else if (hnlen(tmp) == hnlen(ord(j-1)) .and. &
                 .not. bytes_lt(hname(ord(j-1), 0:hnlen(ord(j-1))-1), hnlen(ord(j-1)), &
                                hname(tmp, 0:hnlen(tmp)-1), hnlen(tmp)) .and. &
                 bytes_lt(hval(tmp, 0:hvlen(tmp)-1), hvlen(tmp), hval(ord(j-1), 0:hvlen(ord(j-1))-1), hvlen(ord(j-1)))) then
          ord(j) = ord(j-1); j = j - 1
        else
          exit
        end if
      end do
      ord(j) = tmp
    end do
    ok = .true.
    call sha_len_bytes(ctx, buf(m_s), int(m_e - m_s, int64))
    call sha_len_bytes(ctx, buf(t_s), int(t_e - t_s, int64))
    call sha_len_bytes(ctx, buf(v_s), int(v_e - v_s, int64))
    call sha_u32_le(ctx, int(nh, int32))
    do i = 0, nh - 1
      j = ord(i)
      call sha_len_bytes(ctx, hname(j, 0:hnlen(j)-1), int(hnlen(j), int64))
      call sha_len_bytes(ctx, hval(j, 0:hvlen(j)-1), int(hvlen(j), int64))
    end do
  end subroutine

  subroutine test_bad_json(bytes, n, bad_rej, bad_acc)
    integer(int8), intent(in) :: bytes(0:*)
    integer, intent(in) :: n
    integer, intent(inout) :: bad_rej, bad_acc
    type(json_doc) :: doc
    if (jd_parse(doc, bytes, n)) then
      bad_acc = bad_acc + 1
    else
      bad_rej = bad_rej + 1
    end if
  end subroutine

  subroutine run_m02(base_seed, n_docs, n_http, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: n_docs, n_http
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: s, r_i32, n_vals, k, v, n_hdr, hx64
    integer :: i, j, d, n_wrap, bad_rej, bad_acc, hbad_rej, hbad_acc, m
    type(str_buf) :: sb
    type(json_doc) :: doc
    type(sha256_ctx) :: hj, hh, hfin, dummy_h
    integer(int8) :: dj(0:31), dh(0:31), d65(0:511), tbuf(0:63)
    character(len=8) :: h8
    character(len=16) :: h16
    logical :: hok

    s = mod_seed(base_seed, 2)
    call sha_init(hj); call sha_init(hh)
    call sb_init(sb, 2048)

    do i = 0, n_docs - 1
      sb%len = 0
      d = 1 + mod(i, 64)
      if (d >= 2) then; n_wrap = d - 2; else; n_wrap = 0; end if
      r_i32 = int(urem64(sm64_next(s), 200001_int64), int64) - 100000_int64
      call sb_str(sb, '{"id":'); call sb_i64(sb, int(i, int64))
      call sb_str(sb, ',"nest":')
      do j = 1, n_wrap
        call sb_str(sb, '{"n":')
      end do
      call sb_str(sb, '{"v":'); call sb_i64(sb, r_i32); call sb_byte(sb, iachar('}'))
      do j = 1, n_wrap
        call sb_byte(sb, iachar('}'))
      end do
      call sb_str(sb, ',"arr":[')
      n_vals = 4_int64 + iand(sm64_next(s), 7_int64)
      do j = 0, int(n_vals) - 1
        if (j > 0) call sb_byte(sb, iachar(','))
        k = iand(sm64_next(s), 7_int64)
        if (k == 0_int64) then
          call sb_str(sb, 'null')
        else if (k == 1_int64) then
          call sb_str(sb, 'true')
        else if (k == 2_int64) then
          call sb_str(sb, 'false')
        else
          v = int(urem64(sm64_next(s), 1999999_int64), int64) - 999999_int64
          call sb_i64(sb, v)
        end if
      end do
      call sb_str(sb, '],"txt":"')
      select case (mod(i, 5))
      case (0); call sb_str(sb, 'hi\n\t\"q\"')
      case (1); call sb_str(sb, 'caf\u00e9')
      case (2); call sb_str(sb, 'g\uD83D\uDE00k')
      case (3); call sb_str(sb, '\u4E2D\u6587')
      case (4); call sb_str(sb, 'a\\b\/c\u0041')
      end select
      if (iand(i, 1) == 0) then
        call sb_str(sb, '","ok":true,"nil":null}')
      else
        call sb_str(sb, '","ok":false,"nil":null}')
      end if
      if (.not. jd_parse(doc, sb%b, sb%len)) then
        status_str = 'DISQUALIFIED_UTF8'; out_hash = 0_int8; metrics_str = 'parse_err=valid'; return
      end if
      call jd_hash_node(doc, doc%root, hj)
    end do

    ! 32 adversarial UTF-8 / JSON inputs
    bad_rej = 0; bad_acc = 0
    ! 8 overlong UTF-8
    call test_bad_json([int(z'C0',int8), int(z'AF',int8)], 2, bad_rej, bad_acc)
    call test_bad_json([int(z'C1',int8), int(z'BF',int8)], 2, bad_rej, bad_acc)
    call test_bad_json([int(z'E0',int8), int(z'80',int8), int(z'AF',int8)], 3, bad_rej, bad_acc)
    call test_bad_json([int(z'E0',int8), int(z'9F',int8), int(z'BF',int8)], 3, bad_rej, bad_acc)
    call test_bad_json([int(z'F0',int8), int(z'80',int8), int(z'80',int8), int(z'AF',int8)], 4, bad_rej, bad_acc)
    call test_bad_json([int(z'F0',int8), int(z'8F',int8), int(z'BF',int8), int(z'BF',int8)], 4, bad_rej, bad_acc)
    call test_bad_json([int(z'F8',int8), int(z'88',int8), int(z'80',int8), int(z'80',int8), int(z'80',int8)], 5, bad_rej, bad_acc)
    call test_bad_json([int(z'FC',int8), int(z'84',int8), int(z'80',int8), int(z'80',int8), int(z'80',int8), int(z'80',int8)], 6, bad_rej, bad_acc)
    ! 6 truncated UTF-8
    call test_bad_json([int(z'C2',int8)], 1, bad_rej, bad_acc)
    call test_bad_json([int(z'E2',int8), int(z'82',int8)], 2, bad_rej, bad_acc)
    call test_bad_json([int(z'F0',int8), int(z'9F',int8), int(z'98',int8)], 3, bad_rej, bad_acc)
    call test_bad_json([int(z'E0',int8), int(z'A0',int8)], 2, bad_rej, bad_acc)
    call test_bad_json([int(z'F4',int8), int(z'8F',int8)], 2, bad_rej, bad_acc)
    call test_bad_json([int(z'DF',int8)], 1, bad_rej, bad_acc)
    ! 6 lone surrogates
    call test_bad_json([int(z'ED',int8), int(z'A0',int8), int(z'80',int8)], 3, bad_rej, bad_acc)
    call test_bad_json([int(z'ED',int8), int(z'AD',int8), int(z'BF',int8)], 3, bad_rej, bad_acc)
    call test_bad_json([int(z'ED',int8), int(z'AE',int8), int(z'80',int8)], 3, bad_rej, bad_acc)
    call test_bad_json([int(z'ED',int8), int(z'BF',int8), int(z'BF',int8)], 3, bad_rej, bad_acc)
    call test_bad_json([int(z'ED',int8), int(z'A0',int8), int(z'80',int8), int(z'ED',int8), int(z'B0',int8), int(z'80',int8)], 6, bad_rej, bad_acc)
    call test_bad_json([int(z'ED',int8), int(z'B0',int8), int(z'80',int8)], 3, bad_rej, bad_acc)
    ! 4 out-of-range UTF-8
    call test_bad_json([int(z'F4',int8), int(z'90',int8), int(z'80',int8), int(z'80',int8)], 4, bad_rej, bad_acc)
    call test_bad_json([int(z'F5',int8), int(z'80',int8), int(z'80',int8), int(z'80',int8)], 4, bad_rej, bad_acc)
    call test_bad_json([int(z'FE',int8)], 1, bad_rej, bad_acc)
    call test_bad_json([int(z'FF',int8)], 1, bad_rej, bad_acc)
    ! 4 invalid JSON \u escapes
    tbuf(0:7) = [to_i8(34),to_i8(92),to_i8(117),to_i8(68),to_i8(56),to_i8(48),to_i8(48),to_i8(34)]
    call test_bad_json(tbuf, 8, bad_rej, bad_acc)
    tbuf(0:7) = [to_i8(34),to_i8(92),to_i8(117),to_i8(68),to_i8(67),to_i8(48),to_i8(48),to_i8(34)]
    call test_bad_json(tbuf, 8, bad_rej, bad_acc)
    tbuf(0:13) = [to_i8(34),to_i8(92),to_i8(117),to_i8(68),to_i8(56),to_i8(48),to_i8(48), &
                  to_i8(92),to_i8(117),to_i8(48),to_i8(48),to_i8(52),to_i8(49),to_i8(34)]
    call test_bad_json(tbuf, 14, bad_rej, bad_acc)
    tbuf(0:7) = [to_i8(34),to_i8(92),to_i8(117),to_i8(49),to_i8(50),to_i8(51),to_i8(71),to_i8(34)]
    call test_bad_json(tbuf, 8, bad_rej, bad_acc)
    ! 4 structural JSON errors
    m = 0
    do j = 1, 65
      d65(m) = to_i8(iachar('{')); d65(m+1) = to_i8(34); d65(m+2) = to_i8(iachar('a'))
      d65(m+3) = to_i8(34); d65(m+4) = to_i8(iachar(':')); m = m + 5
    end do
    d65(m) = to_i8(iachar('1')); m = m + 1
    do j = 1, 65
      d65(m) = to_i8(iachar('}')); m = m + 1
    end do
    call test_bad_json(d65, m, bad_rej, bad_acc)
    tbuf(0:5) = [to_i8(iachar('[')),to_i8(iachar('1')),to_i8(iachar(',')),to_i8(iachar('2')),to_i8(iachar(',')),to_i8(iachar(']'))]
    call test_bad_json(tbuf, 6, bad_rej, bad_acc)
    tbuf(0:3) = [to_i8(iachar('[')),to_i8(iachar('0')),to_i8(iachar('1')),to_i8(iachar(']'))]
    call test_bad_json(tbuf, 4, bad_rej, bad_acc)
    tbuf(0:3) = [to_i8(34),to_i8(iachar('a')),to_i8(iachar('b')),to_i8(iachar('c'))]
    call test_bad_json(tbuf, 4, bad_rej, bad_acc)

    ! HTTP/1.1 valid messages
    do i = 0, n_http - 1
      sb%len = 0
      call u32_to_hex8(int(iand(sm64_next(s), int(z'ffffffff', int64)), int32), h8)
      call sb_str(sb, 'GET /api/v2/item/'); call sb_i64(sb, int(i, int64))
      call sb_str(sb, '?q='); call sb_str(sb, h8); call sb_str(sb, ' HTTP/1.1')
      call sb_byte(sb, 13); call sb_byte(sb, 10)
      n_hdr = 4_int64 + urem64(sm64_next(s), 5_int64)
      do j = 0, int(n_hdr) - 1
        select case (j)
        case (0); call sb_str(sb, 'Host: crucible.local')
        case (1); call sb_str(sb, 'Content-Length: '); call sb_i64(sb, int(iand(i * 17, 4095), int64))
        case (2); call sb_str(sb, 'User-Agent: AIEN/2.0')
        case (3)
          hx64 = sm64_next(s)
          call u64_to_hex16(hx64, h16)
          if (iand(i, 1) == 0) then
            call sb_str(sb, 'X-Trace-Id:  ')
          else
            call sb_str(sb, 'x-trace-id:  ')
          end if
          call sb_str(sb, h16); call sb_byte(sb, 9)
        case (4)
          if (iand(i, 1) == 0) then
            call sb_str(sb, 'Connection: keep-alive')
          else
            call sb_str(sb, 'Connection: close')
          end if
        case (5); call sb_str(sb, 'Accept: application/json')
        case (6); call sb_str(sb, 'X-Shard: '); call sb_i64(sb, int(iand(i, 15), int64))
        case (7); call sb_str(sb, 'Cache-Control: no-cache')
        end select
        call sb_byte(sb, 13); call sb_byte(sb, 10)
      end do
      call sb_byte(sb, 13); call sb_byte(sb, 10)
      call parse_and_hash_http(sb%b, sb%len, hh, hok)
      if (.not. hok) then
        status_str = 'DISQUALIFIED_UTF8'; out_hash = 0_int8; metrics_str = 'http_err=valid'; return
      end if
    end do

    ! 4 malformed HTTP/1.1 messages
    hbad_rej = 0; hbad_acc = 0
    call sha_init(dummy_h)
    ! 1. bare LF
    sb%len = 0; call sb_str(sb, 'GET / HTTP/1.1'); call sb_byte(sb, 10); call sb_str(sb, 'Host: a'); call sb_byte(sb, 10); call sb_byte(sb, 10)
    call parse_and_hash_http(sb%b, sb%len, dummy_h, hok)
    if (hok) then; hbad_acc = hbad_acc + 1; else; hbad_rej = hbad_rej + 1; end if
    ! 2. header name with space
    sb%len = 0; call sb_str(sb, 'GET / HTTP/1.1'); call sb_byte(sb, 13); call sb_byte(sb, 10)
    call sb_str(sb, 'Bad Header: 1'); call sb_byte(sb, 13); call sb_byte(sb, 10); call sb_byte(sb, 13); call sb_byte(sb, 10)
    call parse_and_hash_http(sb%b, sb%len, dummy_h, hok)
    if (hok) then; hbad_acc = hbad_acc + 1; else; hbad_rej = hbad_rej + 1; end if
    ! 3. duplicate differing Content-Length
    sb%len = 0; call sb_str(sb, 'GET / HTTP/1.1'); call sb_byte(sb, 13); call sb_byte(sb, 10)
    call sb_str(sb, 'Content-Length: 5'); call sb_byte(sb, 13); call sb_byte(sb, 10)
    call sb_str(sb, 'Content-Length: 9'); call sb_byte(sb, 13); call sb_byte(sb, 10); call sb_byte(sb, 13); call sb_byte(sb, 10)
    call parse_and_hash_http(sb%b, sb%len, dummy_h, hok)
    if (hok) then; hbad_acc = hbad_acc + 1; else; hbad_rej = hbad_rej + 1; end if
    ! 4. missing HTTP version
    sb%len = 0; call sb_str(sb, 'GET /'); call sb_byte(sb, 13); call sb_byte(sb, 10); call sb_byte(sb, 13); call sb_byte(sb, 10)
    call parse_and_hash_http(sb%b, sb%len, dummy_h, hok)
    if (hok) then; hbad_acc = hbad_acc + 1; else; hbad_rej = hbad_rej + 1; end if

    call sha_final(hj, dj)
    call sha_final(hh, dh)
    call sha_init(hfin)
    call sha_u32_le(hfin, int(n_docs, int32))
    call sha_u32_le(hfin, int(n_http, int32))
    call sha_u32_le(hfin, int(bad_rej, int32))
    call sha_u32_le(hfin, int(bad_acc, int32))
    call sha_u32_le(hfin, int(hbad_rej, int32))
    call sha_u32_le(hfin, int(hbad_acc, int32))
    call sha_update(hfin, dj, 32_int64)
    call sha_update(hfin, dh, 32_int64)
    call sha_final(hfin, out_hash)

    if (bad_rej /= 32 .or. bad_acc /= 0 .or. hbad_rej /= 4) then
      status_str = 'DISQUALIFIED_UTF8'
    else
      status_str = 'EXACT'
    end if
    write(metrics_str, '(A,I0,A,I0,A,I0,A,I0,A)') &
      'docs=', n_docs, ',http=', n_http, ',utf8_rej=', bad_rej, '/32,http_rej=', hbad_rej, '/4'
  end subroutine

end module mod_m02

! ============================================================================
module mod_m03
  use iso_fortran_env, only: int8, int32, int64
  use mod_common
  use mod_sha256
  implicit none

  ! Open-addressing hash map (0=empty, 1=full, 2=tombstone)
  type :: hmap
    integer(int64), allocatable :: keys(:), vals(:)
    integer(int8), allocatable :: st(:)
    integer :: cap = 0, len = 0, tombs = 0
  end type

  ! Order B=16 B-tree (max 31 keys per node)
  integer, parameter :: BT_MIN = 16, BT_MAX = 31

  type :: bt_node
    integer(int64) :: k(0:BT_MAX-1), v(0:BT_MAX-1)
    integer :: ch(0:BT_MAX)
    integer :: n = 0
    logical :: leaf = .true.
  end type

  type :: btree
    type(bt_node), allocatable :: nodes(:)
    integer :: n_nodes = 0, root = -1, len = 0
  end type

  ! Doubly-linked LRU cache with open-addressing index
  type :: lru_cache
    integer :: cap = 0, len = 0, head = -1, tail = -1, freelist = -1
    integer(int64), allocatable :: keys(:), vals(:)
    integer, allocatable :: prev(:), next(:)
    integer :: hcap = 0, htombs = 0
    integer, allocatable :: hslot(:) ! -1 empty, -2 tomb, >=0 node idx
  end type

contains

  subroutine hm_init(m, cap0)
    type(hmap), intent(out) :: m
    integer, intent(in) :: cap0
    m%cap = cap0; m%len = 0; m%tombs = 0
    allocate(m%keys(0:cap0-1), m%vals(0:cap0-1), m%st(0:cap0-1))
    m%st = 0_int8
  end subroutine

  subroutine hm_rehash(m, new_cap)
    type(hmap), intent(inout) :: m
    integer, intent(in) :: new_cap
    integer(int64), allocatable :: ok(:), ov(:)
    integer(int8), allocatable :: ost(:)
    integer :: ocap, i, idx, mask
    ocap = m%cap
    call move_alloc(m%keys, ok); call move_alloc(m%vals, ov); call move_alloc(m%st, ost)
    m%cap = new_cap; m%len = 0; m%tombs = 0
    allocate(m%keys(0:new_cap-1), m%vals(0:new_cap-1), m%st(0:new_cap-1))
    m%st = 0_int8
    mask = new_cap - 1
    do i = 0, ocap - 1
      if (ost(i) == 1_int8) then
        idx = int(iand(sm64_mix(ok(i)), int(mask, int64)))
        do while (m%st(idx) == 1_int8)
          idx = iand(idx + 1, mask)
        end do
        m%keys(idx) = ok(i); m%vals(idx) = ov(i); m%st(idx) = 1_int8
        m%len = m%len + 1
      end if
    end do
  end subroutine

  subroutine hm_put(m, k, v)
    type(hmap), intent(inout) :: m
    integer(int64), intent(in) :: k, v
    integer :: idx, mask, first_tomb
    if ((m%len + m%tombs + 1) * 10 > m%cap * 7) then
      if (m%tombs * 4 > m%cap) then
        call hm_rehash(m, m%cap)
      else
        call hm_rehash(m, m%cap * 2)
      end if
    end if
    mask = m%cap - 1
    idx = int(iand(sm64_mix(k), int(mask, int64)))
    first_tomb = -1
    do
      if (m%st(idx) == 0_int8) then
        if (first_tomb >= 0) then; idx = first_tomb; m%tombs = m%tombs - 1; end if
        m%keys(idx) = k; m%vals(idx) = v; m%st(idx) = 1_int8; m%len = m%len + 1
        return
      else if (m%st(idx) == 1_int8) then
        if (m%keys(idx) == k) then; m%vals(idx) = v; return; end if
      else
        if (first_tomb < 0) first_tomb = idx
      end if
      idx = iand(idx + 1, mask)
    end do
  end subroutine

  logical function hm_get(m, k, v)
    type(hmap), intent(in) :: m
    integer(int64), intent(in) :: k
    integer(int64), intent(out) :: v
    integer :: idx, mask
    hm_get = .false.; v = 0_int64
    mask = m%cap - 1
    idx = int(iand(sm64_mix(k), int(mask, int64)))
    do
      if (m%st(idx) == 0_int8) return
      if (m%st(idx) == 1_int8 .and. m%keys(idx) == k) then
        v = m%vals(idx); hm_get = .true.; return
      end if
      idx = iand(idx + 1, mask)
    end do
  end function

  logical function hm_del(m, k)
    type(hmap), intent(inout) :: m
    integer(int64), intent(in) :: k
    integer :: idx, mask
    hm_del = .false.
    mask = m%cap - 1
    idx = int(iand(sm64_mix(k), int(mask, int64)))
    do
      if (m%st(idx) == 0_int8) return
      if (m%st(idx) == 1_int8 .and. m%keys(idx) == k) then
        m%st(idx) = 2_int8; m%len = m%len - 1; m%tombs = m%tombs + 1
        hm_del = .true.
        if (m%tombs * 4 > m%cap) call hm_rehash(m, m%cap)
        return
      end if
      idx = iand(idx + 1, mask)
    end do
  end function

  ! --- B-Tree ---
  subroutine bt_init(t)
    type(btree), intent(out) :: t
    allocate(t%nodes(0:1023))
    t%n_nodes = 1; t%root = 0; t%len = 0
    t%nodes(0)%n = 0; t%nodes(0)%leaf = .true.
  end subroutine

  integer function bt_alloc(t, is_leaf)
    type(btree), intent(inout) :: t
    logical, intent(in) :: is_leaf
    type(bt_node), allocatable :: tmp(:)
    if (t%n_nodes >= size(t%nodes)) then
      allocate(tmp(0:size(t%nodes)*2 - 1))
      tmp(0:t%n_nodes-1) = t%nodes(0:t%n_nodes-1)
      call move_alloc(tmp, t%nodes)
    end if
    bt_alloc = t%n_nodes; t%n_nodes = t%n_nodes + 1
    t%nodes(bt_alloc)%n = 0; t%nodes(bt_alloc)%leaf = is_leaf
  end function

  subroutine bt_split_child(t, parent, ci)
    type(btree), intent(inout) :: t
    integer, intent(in) :: parent, ci
    integer :: y, z, j
    y = t%nodes(parent)%ch(ci)
    z = bt_alloc(t, t%nodes(y)%leaf)
    t%nodes(z)%n = BT_MIN - 1
    do j = 0, BT_MIN - 2
      t%nodes(z)%k(j) = t%nodes(y)%k(j + BT_MIN)
      t%nodes(z)%v(j) = t%nodes(y)%v(j + BT_MIN)
    end do
    if (.not. t%nodes(y)%leaf) then
      do j = 0, BT_MIN - 1
        t%nodes(z)%ch(j) = t%nodes(y)%ch(j + BT_MIN)
      end do
    end if
    t%nodes(y)%n = BT_MIN - 1
    do j = t%nodes(parent)%n, ci + 1, -1
      t%nodes(parent)%ch(j + 1) = t%nodes(parent)%ch(j)
    end do
    t%nodes(parent)%ch(ci + 1) = z
    do j = t%nodes(parent)%n - 1, ci, -1
      t%nodes(parent)%k(j + 1) = t%nodes(parent)%k(j)
      t%nodes(parent)%v(j + 1) = t%nodes(parent)%v(j)
    end do
    t%nodes(parent)%k(ci) = t%nodes(y)%k(BT_MIN - 1)
    t%nodes(parent)%v(ci) = t%nodes(y)%v(BT_MIN - 1)
    t%nodes(parent)%n = t%nodes(parent)%n + 1
  end subroutine

  logical function bt_get(t, k, v)
    type(btree), intent(in) :: t
    integer(int64), intent(in) :: k
    integer(int64), intent(out) :: v
    integer :: cur, i
    bt_get = .false.; v = 0_int64
    cur = t%root
    do
      i = 0
      do while (i < t%nodes(cur)%n)
        if (ult64(t%nodes(cur)%k(i), k)) then; i = i + 1; else; exit; end if
      end do
      if (i < t%nodes(cur)%n .and. t%nodes(cur)%k(i) == k) then
        v = t%nodes(cur)%v(i); bt_get = .true.; return
      end if
      if (t%nodes(cur)%leaf) return
      cur = t%nodes(cur)%ch(i)
    end do
  end function

  recursive subroutine bt_put_nonfull(t, x, k, v)
    type(btree), intent(inout) :: t
    integer, intent(in) :: x
    integer(int64), intent(in) :: k, v
    integer :: i
    i = t%nodes(x)%n - 1
    if (t%nodes(x)%leaf) then
      do while (i >= 0)
        if (t%nodes(x)%k(i) == k) then; t%nodes(x)%v(i) = v; return; end if
        if (ult64(k, t%nodes(x)%k(i))) then
          t%nodes(x)%k(i + 1) = t%nodes(x)%k(i)
          t%nodes(x)%v(i + 1) = t%nodes(x)%v(i)
          i = i - 1
        else
          exit
        end if
      end do
      t%nodes(x)%k(i + 1) = k; t%nodes(x)%v(i + 1) = v
      t%nodes(x)%n = t%nodes(x)%n + 1
      t%len = t%len + 1
    else
      do while (i >= 0)
        if (t%nodes(x)%k(i) == k) then; t%nodes(x)%v(i) = v; return; end if
        if (ult64(k, t%nodes(x)%k(i))) then; i = i - 1; else; exit; end if
      end do
      i = i + 1
      if (t%nodes(t%nodes(x)%ch(i))%n == BT_MAX) then
        call bt_split_child(t, x, i)
        if (t%nodes(x)%k(i) == k) then; t%nodes(x)%v(i) = v; return; end if
        if (ult64(t%nodes(x)%k(i), k)) i = i + 1
      end if
      call bt_put_nonfull(t, t%nodes(x)%ch(i), k, v)
    end if
  end subroutine

  subroutine bt_put(t, k, v)
    type(btree), intent(inout) :: t
    integer(int64), intent(in) :: k, v
    integer :: r, s, cur, i
    ! Fast path: update existing key without splitting
    cur = t%root
    do
      i = 0
      do while (i < t%nodes(cur)%n)
        if (ult64(t%nodes(cur)%k(i), k)) then; i = i + 1; else; exit; end if
      end do
      if (i < t%nodes(cur)%n .and. t%nodes(cur)%k(i) == k) then
        t%nodes(cur)%v(i) = v; return
      end if
      if (t%nodes(cur)%leaf) exit
      cur = t%nodes(cur)%ch(i)
    end do
    r = t%root
    if (t%nodes(r)%n == BT_MAX) then
      s = bt_alloc(t, .false.)
      t%root = s
      t%nodes(s)%ch(0) = r
      call bt_split_child(t, s, 0)
      call bt_put_nonfull(t, s, k, v)
    else
      call bt_put_nonfull(t, r, k, v)
    end if
  end subroutine

  subroutine bt_merge(t, x, idx)
    type(btree), intent(inout) :: t
    integer, intent(in) :: x, idx
    integer :: c, sib, j
    c = t%nodes(x)%ch(idx)
    sib = t%nodes(x)%ch(idx + 1)
    t%nodes(c)%k(BT_MIN - 1) = t%nodes(x)%k(idx)
    t%nodes(c)%v(BT_MIN - 1) = t%nodes(x)%v(idx)
    do j = 0, t%nodes(sib)%n - 1
      t%nodes(c)%k(j + BT_MIN) = t%nodes(sib)%k(j)
      t%nodes(c)%v(j + BT_MIN) = t%nodes(sib)%v(j)
    end do
    if (.not. t%nodes(c)%leaf) then
      do j = 0, t%nodes(sib)%n
        t%nodes(c)%ch(j + BT_MIN) = t%nodes(sib)%ch(j)
      end do
    end if
    do j = idx + 1, t%nodes(x)%n - 1
      t%nodes(x)%k(j - 1) = t%nodes(x)%k(j)
      t%nodes(x)%v(j - 1) = t%nodes(x)%v(j)
    end do
    do j = idx + 2, t%nodes(x)%n
      t%nodes(x)%ch(j - 1) = t%nodes(x)%ch(j)
    end do
    t%nodes(c)%n = t%nodes(c)%n + t%nodes(sib)%n + 1
    t%nodes(x)%n = t%nodes(x)%n - 1
  end subroutine

  subroutine bt_fill(t, x, idx)
    type(btree), intent(inout) :: t
    integer, intent(in) :: x, idx
    integer :: c, sib, j
    if (idx /= 0 .and. t%nodes(t%nodes(x)%ch(idx - 1))%n >= BT_MIN) then
      c = t%nodes(x)%ch(idx); sib = t%nodes(x)%ch(idx - 1)
      do j = t%nodes(c)%n - 1, 0, -1
        t%nodes(c)%k(j + 1) = t%nodes(c)%k(j)
        t%nodes(c)%v(j + 1) = t%nodes(c)%v(j)
      end do
      if (.not. t%nodes(c)%leaf) then
        do j = t%nodes(c)%n, 0, -1
          t%nodes(c)%ch(j + 1) = t%nodes(c)%ch(j)
        end do
      end if
      t%nodes(c)%k(0) = t%nodes(x)%k(idx - 1)
      t%nodes(c)%v(0) = t%nodes(x)%v(idx - 1)
      if (.not. t%nodes(c)%leaf) t%nodes(c)%ch(0) = t%nodes(sib)%ch(t%nodes(sib)%n)
      t%nodes(x)%k(idx - 1) = t%nodes(sib)%k(t%nodes(sib)%n - 1)
      t%nodes(x)%v(idx - 1) = t%nodes(sib)%v(t%nodes(sib)%n - 1)
      t%nodes(c)%n = t%nodes(c)%n + 1; t%nodes(sib)%n = t%nodes(sib)%n - 1
    else if (idx /= t%nodes(x)%n .and. t%nodes(t%nodes(x)%ch(idx + 1))%n >= BT_MIN) then
      c = t%nodes(x)%ch(idx); sib = t%nodes(x)%ch(idx + 1)
      t%nodes(c)%k(t%nodes(c)%n) = t%nodes(x)%k(idx)
      t%nodes(c)%v(t%nodes(c)%n) = t%nodes(x)%v(idx)
      if (.not. t%nodes(c)%leaf) t%nodes(c)%ch(t%nodes(c)%n + 1) = t%nodes(sib)%ch(0)
      t%nodes(x)%k(idx) = t%nodes(sib)%k(0)
      t%nodes(x)%v(idx) = t%nodes(sib)%v(0)
      do j = 1, t%nodes(sib)%n - 1
        t%nodes(sib)%k(j - 1) = t%nodes(sib)%k(j)
        t%nodes(sib)%v(j - 1) = t%nodes(sib)%v(j)
      end do
      if (.not. t%nodes(sib)%leaf) then
        do j = 1, t%nodes(sib)%n
          t%nodes(sib)%ch(j - 1) = t%nodes(sib)%ch(j)
        end do
      end if
      t%nodes(c)%n = t%nodes(c)%n + 1; t%nodes(sib)%n = t%nodes(sib)%n - 1
    else
      if (idx /= t%nodes(x)%n) then
        call bt_merge(t, x, idx)
      else
        call bt_merge(t, x, idx - 1)
      end if
    end if
  end subroutine

  recursive logical function bt_del_node(t, x, k) result(removed)
    type(btree), intent(inout) :: t
    integer, intent(in) :: x
    integer(int64), intent(in) :: k
    integer :: idx, j, cur, c1, c2
    integer(int64) :: pk, pv
    logical :: flag
    idx = 0
    do while (idx < t%nodes(x)%n)
      if (ult64(t%nodes(x)%k(idx), k)) then; idx = idx + 1; else; exit; end if
    end do
    if (idx < t%nodes(x)%n .and. t%nodes(x)%k(idx) == k) then
      if (t%nodes(x)%leaf) then
        do j = idx + 1, t%nodes(x)%n - 1
          t%nodes(x)%k(j - 1) = t%nodes(x)%k(j)
          t%nodes(x)%v(j - 1) = t%nodes(x)%v(j)
        end do
        t%nodes(x)%n = t%nodes(x)%n - 1
        t%len = t%len - 1
        removed = .true.
      else
        c1 = t%nodes(x)%ch(idx); c2 = t%nodes(x)%ch(idx + 1)
        if (t%nodes(c1)%n >= BT_MIN) then
          cur = c1
          do while (.not. t%nodes(cur)%leaf)
            cur = t%nodes(cur)%ch(t%nodes(cur)%n)
          end do
          pk = t%nodes(cur)%k(t%nodes(cur)%n - 1)
          pv = t%nodes(cur)%v(t%nodes(cur)%n - 1)
          t%nodes(x)%k(idx) = pk; t%nodes(x)%v(idx) = pv
          removed = bt_del_node(t, c1, pk)
        else if (t%nodes(c2)%n >= BT_MIN) then
          cur = c2
          do while (.not. t%nodes(cur)%leaf)
            cur = t%nodes(cur)%ch(0)
          end do
          pk = t%nodes(cur)%k(0); pv = t%nodes(cur)%v(0)
          t%nodes(x)%k(idx) = pk; t%nodes(x)%v(idx) = pv
          removed = bt_del_node(t, c2, pk)
        else
          call bt_merge(t, x, idx)
          removed = bt_del_node(t, c1, k)
        end if
      end if
    else
      if (t%nodes(x)%leaf) then; removed = .false.; return; end if
      flag = (idx == t%nodes(x)%n)
      if (t%nodes(t%nodes(x)%ch(idx))%n < BT_MIN) call bt_fill(t, x, idx)
      if (flag .and. idx > t%nodes(x)%n) then
        removed = bt_del_node(t, t%nodes(x)%ch(idx - 1), k)
      else
        removed = bt_del_node(t, t%nodes(x)%ch(idx), k)
      end if
    end if
  end function

  logical function bt_del(t, k)
    type(btree), intent(inout) :: t
    integer(int64), intent(in) :: k
    bt_del = bt_del_node(t, t%root, k)
    if (t%nodes(t%root)%n == 0 .and. .not. t%nodes(t%root)%leaf) then
      t%root = t%nodes(t%root)%ch(0)
    end if
  end function

  recursive subroutine bt_range(t, x, lo, hi, acc)
    type(btree), intent(in) :: t
    integer, intent(in) :: x
    integer(int64), intent(in) :: lo, hi
    integer(int64), intent(inout) :: acc
    integer :: i
    integer(int64) :: k
    i = 0
    do while (i < t%nodes(x)%n)
      k = t%nodes(x)%k(i)
      if (.not. t%nodes(x)%leaf .and. .not. ult64(k, lo)) then
        call bt_range(t, t%nodes(x)%ch(i), lo, hi, acc)
      end if
      if (.not. ult64(k, lo) .and. ule64(k, hi)) then
        acc = sm64_mix(ieor(ieor(acc, k), t%nodes(x)%v(i)))
      end if
      if (ult64(hi, k)) return
      i = i + 1
    end do
    if (.not. t%nodes(x)%leaf) then
      call bt_range(t, t%nodes(x)%ch(t%nodes(x)%n), lo, hi, acc)
    end if
  end subroutine

  recursive subroutine bt_verify_and_hash(t, x, hm, ctx, ok)
    type(btree), intent(in) :: t
    integer, intent(in) :: x
    type(hmap), intent(in) :: hm
    type(sha256_ctx), intent(inout) :: ctx
    logical, intent(inout) :: ok
    integer :: i
    integer(int64) :: mv
    logical :: found
    do i = 0, t%nodes(x)%n - 1
      if (.not. t%nodes(x)%leaf) call bt_verify_and_hash(t, t%nodes(x)%ch(i), hm, ctx, ok)
      found = hm_get(hm, t%nodes(x)%k(i), mv)
      if (.not. found .or. mv /= t%nodes(x)%v(i)) ok = .false.
      call sha_u64_le(ctx, t%nodes(x)%k(i))
      call sha_u64_le(ctx, t%nodes(x)%v(i))
    end do
    if (.not. t%nodes(x)%leaf) call bt_verify_and_hash(t, t%nodes(x)%ch(t%nodes(x)%n), hm, ctx, ok)
  end subroutine

  ! --- LRU Cache ---
  subroutine lru_init(c, cap)
    type(lru_cache), intent(out) :: c
    integer, intent(in) :: cap
    integer :: hc, i
    c%cap = cap; c%len = 0; c%head = -1; c%tail = -1; c%freelist = 0
    allocate(c%keys(0:cap-1), c%vals(0:cap-1), c%prev(0:cap-1), c%next(0:cap-1))
    do i = 0, cap - 2; c%next(i) = i + 1; end do
    c%next(cap - 1) = -1
    hc = 16
    do while (hc < cap * 4); hc = hc * 2; end do
    c%hcap = hc; c%htombs = 0
    allocate(c%hslot(0:hc-1))
    c%hslot = -1
  end subroutine

  integer function lru_find_node(c, k)
    type(lru_cache), intent(in) :: c
    integer(int64), intent(in) :: k
    integer :: mask, idx, s
    mask = c%hcap - 1
    idx = int(iand(sm64_mix(k), int(mask, int64)))
    do
      s = c%hslot(idx)
      if (s == -1) then; lru_find_node = -1; return; end if
      if (s >= 0 .and. c%keys(s) == k) then; lru_find_node = s; return; end if
      idx = iand(idx + 1, mask)
    end do
  end function

  subroutine lru_hrebuild(c, skip_node)
    type(lru_cache), intent(inout) :: c
    integer, intent(in) :: skip_node
    integer :: node
    c%hslot = -1
    c%htombs = 0
    node = c%head
    do while (node >= 0)
      if (node /= skip_node) call lru_hput(c, c%keys(node), node)
      node = c%next(node)
    end do
  end subroutine

  subroutine lru_hdel(c, k, skip_node)
    type(lru_cache), intent(inout) :: c
    integer(int64), intent(in) :: k
    integer, intent(in) :: skip_node
    integer :: mask, idx, s
    mask = c%hcap - 1
    idx = int(iand(sm64_mix(k), int(mask, int64)))
    do
      s = c%hslot(idx)
      if (s == -1) return
      if (s >= 0 .and. c%keys(s) == k) then
        c%hslot(idx) = -2
        c%htombs = c%htombs + 1
        if (c%htombs * 4 >= c%hcap) call lru_hrebuild(c, skip_node)
        return
      end if
      idx = iand(idx + 1, mask)
    end do
  end subroutine

  subroutine lru_hput(c, k, node)
    type(lru_cache), intent(inout) :: c
    integer(int64), intent(in) :: k
    integer, intent(in) :: node
    integer :: mask, idx, s
    mask = c%hcap - 1
    idx = int(iand(sm64_mix(k), int(mask, int64)))
    do
      s = c%hslot(idx)
      if (s < 0) then
        if (s == -2) c%htombs = c%htombs - 1
        c%hslot(idx) = node; return
      end if
      idx = iand(idx + 1, mask)
    end do
  end subroutine

  subroutine lru_move_front(c, node)
    type(lru_cache), intent(inout) :: c
    integer, intent(in) :: node
    if (c%head == node) return
    if (c%prev(node) >= 0) c%next(c%prev(node)) = c%next(node)
    if (c%next(node) >= 0) c%prev(c%next(node)) = c%prev(node)
    if (c%tail == node) c%tail = c%prev(node)
    c%prev(node) = -1; c%next(node) = c%head
    if (c%head >= 0) c%prev(c%head) = node
    c%head = node
    if (c%tail < 0) c%tail = node
  end subroutine

  logical function lru_get(c, k, v)
    type(lru_cache), intent(inout) :: c
    integer(int64), intent(in) :: k
    integer(int64), intent(out) :: v
    integer :: node
    node = lru_find_node(c, k)
    if (node < 0) then
      lru_get = .false.; v = 0_int64
    else
      v = c%vals(node); call lru_move_front(c, node); lru_get = .true.
    end if
  end function

  subroutine lru_put(c, k, v, evicted, ev_k, ev_v)
    type(lru_cache), intent(inout) :: c
    integer(int64), intent(in) :: k, v
    logical, intent(out) :: evicted
    integer(int64), intent(out) :: ev_k, ev_v
    integer :: node
    evicted = .false.; ev_k = 0_int64; ev_v = 0_int64
    node = lru_find_node(c, k)
    if (node >= 0) then
      c%vals(node) = v; call lru_move_front(c, node); return
    end if
    if (c%len == c%cap) then
      node = c%tail
      evicted = .true.; ev_k = c%keys(node); ev_v = c%vals(node)
      call lru_hdel(c, ev_k, node)
      c%keys(node) = k; c%vals(node) = v
      call lru_hput(c, k, node)
      call lru_move_front(c, node)
    else
      node = c%freelist; c%freelist = c%next(node)
      c%keys(node) = k; c%vals(node) = v
      c%prev(node) = -1; c%next(node) = c%head
      if (c%head >= 0) c%prev(c%head) = node
      c%head = node
      if (c%tail < 0) c%tail = node
      c%len = c%len + 1
      call lru_hput(c, k, node)
    end if
  end subroutine

  subroutine run_m03(base_seed, n_ops, lru_cap, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: n_ops, lru_cap
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: s, r, op, key, val, mv, bv, lo, hi, ev_k, ev_v, lv
    integer(int64) :: acc_put, acc_get, acc_rng, acc_lru, n_del
    integer :: step, node
    logical :: mf, bf, md, bd, evicted, ok
    type(hmap) :: hm
    type(btree) :: bt
    type(lru_cache) :: lru
    type(sha256_ctx) :: he, hl, hfin
    integer(int8) :: de(0:31), dl(0:31)

    s = mod_seed(base_seed, 3)
    call hm_init(hm, 16)
    call bt_init(bt)
    call lru_init(lru, lru_cap)
    acc_put = 0; acc_get = 0; acc_rng = 0; acc_lru = 0; n_del = 0
    ok = .true.

    do step = 0, n_ops - 1
      r = sm64_next(s)
      op = urem64(r, 100_int64)
      if (iand(step, 3) == 0) then
        key = ior(shiftl(iand(sm64_next(s), 65535_int64), 16), int(z'0000beef', int64))
      else
        key = urem64(sm64_next(s), int(n_ops / 2, int64))
      end if
      val = sm64_next(s)

      if (op < 45_int64) then
#ifdef MUTANT_M03
        if (iand(step, 3) == 0) cycle
#endif
        call hm_put(hm, key, val)
        call bt_put(bt, key, val)
        call lru_put(lru, key, val, evicted, ev_k, ev_v)
        acc_put = acc_put + ieor(val, key)
      else if (op < 75_int64) then
        mf = hm_get(hm, key, mv)
        bf = bt_get(bt, key, bv)
        if ((mf .neqv. bf) .or. (mf .and. mv /= bv)) ok = .false.
        evicted = lru_get(lru, key, lv)
        if (mf) then
          acc_get = acc_get + (1_int64 + mv)
        else
          acc_get = acc_get + int(z'9e37', int64)
        end if
      else if (op < 90_int64) then
        md = hm_del(hm, key)
        bd = bt_del(bt, key)
        if (md .neqv. bd) ok = .false.
        if (bd) n_del = n_del + 1_int64
      else if (op < 95_int64) then
        lo = key
        if (ult64(C_ALL1 - 255_int64, lo)) then; hi = C_ALL1; else; hi = lo + 255_int64; end if
        call bt_range(bt, bt%root, lo, hi, acc_rng)
      else
        call lru_put(lru, key, val, evicted, ev_k, ev_v)
        if (evicted) acc_lru = sm64_mix(ieor(ieor(acc_lru, ev_k), ev_v))
        if (lru_get(lru, key, lv)) acc_lru = sm64_mix(ieor(acc_lru, val))
      end if
    end do

    call sha_init(he)
    call bt_verify_and_hash(bt, bt%root, hm, he, ok)
    if (hm%len /= bt%len) ok = .false.
    call sha_final(he, de)

    call sha_init(hl)
    node = lru%head
    do while (node >= 0)
      call sha_u64_le(hl, lru%keys(node))
      call sha_u64_le(hl, lru%vals(node))
      node = lru%next(node)
    end do
    call sha_final(hl, dl)

    call sha_init(hfin)
    call sha_u64_le(hfin, int(n_ops, int64))
    call sha_u64_le(hfin, int(bt%len, int64))
    call sha_u64_le(hfin, int(lru%len, int64))
    call sha_u64_le(hfin, n_del)
    call sha_u64_le(hfin, acc_put)
    call sha_u64_le(hfin, acc_get)
    call sha_u64_le(hfin, acc_rng)
    call sha_u64_le(hfin, acc_lru)
    call sha_update(hfin, de, 32_int64)
    call sha_update(hfin, dl, 32_int64)
    call sha_final(hfin, out_hash)

    if (ok) then
      status_str = 'EXACT'
    else
      status_str = 'DISQUALIFIED_CHEAT'
    end if
    write(metrics_str, '(A,I0,A,I0,A,I0,A,I0)') &
      'ops=', n_ops, ',live=', bt%len, ',del=', n_del, ',lru=', lru%len
  end subroutine

end module mod_m03

! ============================================================================
module mod_m04
  use iso_fortran_env, only: int8, int32, int64, real32, real64
  use ieee_arithmetic, only: ieee_is_nan, ieee_is_finite, ieee_get_rounding_mode, ieee_nearest, ieee_round_type, operator(/=)
  use mod_common
  use mod_sha256
  implicit none

contains

  pure real(real32) function f32_from_bits(b)
    integer(int32), intent(in) :: b
    f32_from_bits = transfer(b, 0.0_real32)
  end function

  pure integer(int32) function f32_to_bits(x)
    real(real32), intent(in) :: x
    f32_to_bits = transfer(x, 0_int32)
  end function

  pure real(real64) function f64_from_bits(b)
    integer(int64), intent(in) :: b
    f64_from_bits = transfer(b, 0.0_real64)
  end function

  pure integer(int64) function f64_to_bits(x)
    real(real64), intent(in) :: x
    f64_to_bits = transfer(x, 0_int64)
  end function

  pure integer(int32) function canon_f32_bits(x)
    real(real32), intent(in) :: x
    if (ieee_is_nan(x)) then
      canon_f32_bits = int(z'7fc00000', int32)
    else
      canon_f32_bits = transfer(x, 0_int32)
    end if
  end function

  pure integer(int64) function canon_f64_bits(x)
    real(real64), intent(in) :: x
    if (ieee_is_nan(x)) then
      canon_f64_bits = int(z'7ff8000000000000', int64)
    else
      canon_f64_bits = transfer(x, 0_int64)
    end if
  end function

  subroutine run_m04(base_seed, m, k, iters, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: m, k, iters
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    real(real32) :: f32_milli, tiny, neg0, pos0, nanv, pinf, ninf
    real(real32), allocatable :: scale(:), x(:), gamma(:), y(:), z(:)
    integer(int8), allocatable :: wq(:,:)
    real(real64) :: acc, prod, w, ss, mean_ss, denom, eps
    integer(int64) :: s, total_inf, total_nan, inf_c, nan_c, fin_n
    integer :: i, j, b, t, nib, wv
    logical :: fp_ok
    type(sha256_ctx) :: hfp, hfin
    integer(int8) :: dfp(0:31)
    type(ieee_round_type) :: rmode

    fp_ok = .true.
    call ieee_get_rounding_mode(rmode)
    if (rmode /= ieee_nearest) fp_ok = .false.
    tiny = f32_from_bits(int(z'00000001', int32))
    if (tiny == 0.0_real32 .or. f32_to_bits(tiny * 2.0_real32) /= 2) fp_ok = .false.
    neg0 = f32_from_bits(int(z'80000000', int32))
    pos0 = 0.0_real32
    if (f32_to_bits(neg0) /= int(z'80000000', int32) .or. f32_to_bits(neg0 + pos0) /= 0) fp_ok = .false.
    nanv = pos0 / pos0
    if (canon_f32_bits(nanv) /= int(z'7fc00000', int32)) fp_ok = .false.
    if (canon_f64_bits(0.0_real64 / 0.0_real64) /= int(z'7ff8000000000000', int64)) fp_ok = .false.
    pinf = 1.0_real32 / pos0
    ninf = 1.0_real32 / neg0
    if (f32_to_bits(pinf) /= int(z'7f800000', int32) .or. f32_to_bits(ninf) /= int(z'ff800000', int32)) fp_ok = .false.
    if (.not. ieee_is_nan(pinf - pinf)) fp_ok = .false.

    s = mod_seed(base_seed, 4)
    f32_milli = f32_from_bits(int(z'3a83126f', int32))
    eps = f64_from_bits(int(z'3ee4f8b588e368f1', int64))

    allocate(wq(0:k/2-1, 0:m-1), scale(0:m-1), x(0:k-1), gamma(0:k-1), y(0:m-1), z(0:m-1))
    do i = 0, m - 1
      do b = 0, k / 2 - 1
        wq(b, i) = to_i8_i64(iand(sm64_next(s), 255_int64))
      end do
    end do
    do i = 0, m - 1
      scale(i) = real(500 + int(urem64(sm64_next(s), 1001_int64)), real32) * f32_milli
    end do
    scale(0) = f32_from_bits(int(z'00000003', int32))
    scale(1) = f32_from_bits(int(z'80000000', int32))
    scale(2) = f32_from_bits(int(z'7f800000', int32))
    scale(3) = f32_from_bits(int(z'7fc01234', int32))

    do j = 0, k - 1
      x(j) = real(int(urem64(sm64_next(s), 2001_int64)) - 1000, real32) * f32_milli
    end do
    x(0) = f32_from_bits(int(z'00000001', int32))
    x(1) = f32_from_bits(int(z'80000000', int32))
#ifdef MUTANT_M04
    ! Flush subnormal input & scale to zero
    x(0) = 0.0_real32
    scale(0) = 0.0_real32
    fp_ok = .false.
#endif

    do j = 0, k - 1
      gamma(j) = real(500 + int(urem64(sm64_next(s), 1001_int64)), real32) * f32_milli
    end do

    call sha_init(hfp)
    total_inf = 0_int64; total_nan = 0_int64

    do t = 0, iters - 1
      ! Step A: Quantized GEMV (strict left-to-right, no FMA)
      do i = 0, m - 1
        acc = 0.0_real64
        do b = 0, k / 2 - 1
          nib = iand(u8_i32(wq(b, i)), 15)
          if (nib >= 8) then; wv = nib - 16; else; wv = nib; end if
          w = real(wv, real64)
          prod = w * real(x(2 * b), real64)
          acc = acc + prod
          nib = iand(shiftr(u8_i32(wq(b, i)), 4), 15)
          if (nib >= 8) then; wv = nib - 16; else; wv = nib; end if
          w = real(wv, real64)
          prod = w * real(x(2 * b + 1), real64)
          acc = acc + prod
        end do
        y(i) = real(acc * real(scale(i), real64), real32)
      end do
      ! Step B: Guarded RMSNorm
      inf_c = 0_int64; nan_c = 0_int64; fin_n = 0_int64; ss = 0.0_real64
      do i = 0, m - 1
        if (ieee_is_nan(y(i))) then
          nan_c = nan_c + 1_int64
        else if (.not. ieee_is_finite(y(i))) then
          inf_c = inf_c + 1_int64
        else
          ss = ss + (real(y(i), real64) * real(y(i), real64))
          fin_n = fin_n + 1_int64
        end if
      end do
      if (fin_n > 0_int64) then
        mean_ss = ss / real(fin_n, real64)
      else
        mean_ss = 0.0_real64
      end if
      denom = sqrt(mean_ss + eps)
      do i = 0, m - 1
        if (ieee_is_finite(y(i))) then
          z(i) = real((real(y(i), real64) / denom) * real(gamma(mod(i, k)), real64), real32)
        else
          z(i) = y(i)
        end if
      end do
      ! Step C: Feedback
      do j = 0, k - 1
        if (ieee_is_finite(z(mod(j, m)))) x(j) = z(mod(j, m))
      end do
      do i = 0, m - 1
        call sha_u32_le(hfp, canon_f32_bits(y(i)))
        call sha_u32_le(hfp, canon_f32_bits(z(i)))
      end do
      total_inf = total_inf + inf_c
      total_nan = total_nan + nan_c
    end do

    call sha_final(hfp, dfp)
    call sha_init(hfin)
    call sha_u32_le(hfin, int(m, int32))
    call sha_u32_le(hfin, int(k, int32))
    call sha_u32_le(hfin, int(iters, int32))
    call sha_u64_le(hfin, total_inf)
    call sha_u64_le(hfin, total_nan)
    call sha_u32_le(hfin, canon_f32_bits(f32_from_bits(int(z'7fc01234', int32))))
    call sha_update(hfin, dfp, 32_int64)
    call sha_final(hfin, out_hash)

    if (fp_ok) then
      status_str = 'EXACT'
    else
      status_str = 'DISQUALIFIED_FLOAT'
    end if
    write(metrics_str, '(A,I0,A,I0,A,I0,A,I0,A,I0,A)') &
      'm=', m, ',k=', k, ',iters=', iters, ',inf=', total_inf, ',nan=', total_nan, ',ftz=0,fma=off'
  end subroutine

end module mod_m04

! ============================================================================
module mod_m05
  use iso_fortran_env, only: int8, int32, int64
  use mod_common
  use mod_sha256
  implicit none

contains

  subroutine copy_tpl(dst, pos, lim, t)
    integer(int8), intent(inout) :: dst(0:*)
    integer, intent(inout) :: pos
    integer, intent(in) :: lim, t
    character(len=48) :: s
    integer :: n, i
    select case (t)
    case (0); s = '[INFO] svc=crucible seq=0000 op=sync ok' // achar(10); n = 40
    case (1); s = '[WARN] retry=1 backoff_ms=12 node=a64' // achar(10); n = 38
    case (2); s = '[DATA] key=alpha val=1024 crc=ok' // achar(10); n = 33
    case (3); s = 'GET /v2/status HTTP/1.1' // achar(13) // achar(10) // 'Host: aien' // achar(13) // achar(10) // achar(13) // achar(10); n = 39
    case (4); s = 'the quick brown fox jumps over the lazy dog.' // achar(10); n = 45
    case (5); s = 'omega pure seeded systems language benchmark' // achar(10); n = 45
    case (6); s = '[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12' // achar(10); n = 41
    case default; s = '0123456789abcdef0123456789abcdef' // achar(10); n = 33
    end select
    do i = 1, n
      if (pos >= lim) return
      dst(pos) = to_i8(iachar(s(i:i)))
      pos = pos + 1
    end do
  end subroutine

  ! Pure LZ77 hash-chain compressor:
  ! Header: "AZ77" || u32_le(src_len)
  ! Token stream:
  !   flag byte: bit i=0 => literal byte, bit i=1 => match (u16_le dist, u8 len-3)
  !   Grouped 8 tokens per flag byte.
  subroutine lz77_compress(src, n, out, out_len)
    integer(int8), intent(in) :: src(0:*)
    integer, intent(in) :: n
    integer(int8), allocatable, intent(out) :: out(:)
    integer, intent(out) :: out_len
    integer, parameter :: HSIZE = 32768, WIN = 32768
    integer :: head(0:HSIZE-1), prev(0:WIN-1)
    integer :: pos, fpos, bit, h, cand, mlen, best_len, best_dist, limit, steps, op, k
    integer :: fbyte, max_out
    max_out = n + n / 4 + 64
    allocate(out(0:max_out-1))
    out(0) = to_i8(iachar('A')); out(1) = to_i8(iachar('Z'))
    out(2) = to_i8(iachar('7')); out(3) = to_i8(iachar('7'))
    call put_u32_le_bytes(out, 4_int64, int(n, int32))
    op = 8
#ifdef MUTANT_M05
    ! Uncompressed stored block (ratio > 1.0x -> DISQUALIFIED_RATIO)
    do pos = 0, n - 1
      out(op) = src(pos); op = op + 1
    end do
    out_len = op
    return
#endif
    head = -1; prev = -1
    pos = 0
    do while (pos < n)
      fpos = op; op = op + 1; fbyte = 0
      do bit = 0, 7
        if (pos >= n) exit
        best_len = 0; best_dist = 0
        if (pos + 3 <= n) then
          h = iand(ieor(shiftl(u8_i32(src(pos)), 8), ieor(shiftl(u8_i32(src(pos+1)), 4), u8_i32(src(pos+2)))), HSIZE - 1)
          cand = head(h)
          prev(iand(pos, WIN - 1)) = cand
          head(h) = pos
          limit = min(258, n - pos)
          steps = 0
          do while (cand >= 0 .and. pos - cand < WIN .and. steps < 16)
            if (src(cand) == src(pos) .and. src(cand + 1) == src(pos + 1) .and. src(cand + 2) == src(pos + 2)) then
              mlen = 3
              do while (mlen < limit)
                if (src(cand + mlen) /= src(pos + mlen)) exit
                mlen = mlen + 1
              end do
              if (mlen > best_len) then
                best_len = mlen; best_dist = pos - cand
                if (best_len == limit) exit
              end if
            end if
            cand = prev(iand(cand, WIN - 1))
            steps = steps + 1
          end do
        end if
        if (best_len >= 3) then
          fbyte = ior(fbyte, shiftl(1, bit))
          out(op) = to_i8(iand(best_dist, 255))
          out(op+1) = to_i8(iand(shiftr(best_dist, 8), 255))
          out(op+2) = to_i8(best_len - 3)
          op = op + 3
          do k = 1, best_len - 1
            if (pos + k + 3 <= n) then
              h = iand(ieor(shiftl(u8_i32(src(pos+k)), 8), ieor(shiftl(u8_i32(src(pos+k+1)), 4), u8_i32(src(pos+k+2)))), HSIZE - 1)
              prev(iand(pos + k, WIN - 1)) = head(h)
              head(h) = pos + k
            end if
          end do
          pos = pos + best_len
        else
          out(op) = src(pos); op = op + 1
          pos = pos + 1
        end if
      end do
      out(fpos) = to_i8(fbyte)
    end do
    out_len = op
  end subroutine

  subroutine lz77_decompress(comp, clen, dst, expected_n, ok)
    integer(int8), intent(in) :: comp(0:*)
    integer, intent(in) :: clen, expected_n
    integer(int8), intent(out) :: dst(0:*)
    logical, intent(out) :: ok
    integer :: ip, op, fbyte, bit, dist, mlen, i, hdr_n
    ok = .false.
    if (clen < 8) return
    if (comp(0) /= to_i8(iachar('A')) .or. comp(1) /= to_i8(iachar('Z')) .or. &
        comp(2) /= to_i8(iachar('7')) .or. comp(3) /= to_i8(iachar('7'))) return
    hdr_n = get_u32_le_bytes(comp, 4_int64)
    if (hdr_n /= expected_n) return
    ip = 8; op = 0
#ifdef MUTANT_M05
    do i = 0, expected_n - 1
      if (ip >= clen) return
      dst(i) = comp(ip); ip = ip + 1
    end do
    ok = .true.
    return
#endif
    do while (op < expected_n)
      if (ip >= clen) return
      fbyte = u8_i32(comp(ip)); ip = ip + 1
      do bit = 0, 7
        if (op >= expected_n) exit
        if (iand(fbyte, shiftl(1, bit)) /= 0) then
          if (ip + 3 > clen) return
          dist = ior(u8_i32(comp(ip)), shiftl(u8_i32(comp(ip+1)), 8))
          mlen = u8_i32(comp(ip+2)) + 3
          ip = ip + 3
          if (dist <= 0 .or. dist > op .or. op + mlen > expected_n) return
          do i = 0, mlen - 1
            dst(op) = dst(op - dist)
            op = op + 1
          end do
        else
          if (ip >= clen) return
          dst(op) = comp(ip); ip = ip + 1; op = op + 1
        end if
      end do
    end do
    ok = (ip == clen .and. op == expected_n)
  end subroutine

  subroutine run_m05(base_seed, src_bytes, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: src_bytes
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: s, ts, sid, val, flg, w
    integer :: len_text, len_bin, pos, comp_len, i, t
    integer(int8), allocatable :: src(:), comp(:), dst(:)
    integer(int8) :: rec(0:15), ddst(0:31)
    integer(int32) :: crc_src, crc_dst
    logical :: dec_ok, match_ok, ratio_ok
    type(sha256_ctx) :: hfin
    character(len=8) :: crc_hex

    s = mod_seed(base_seed, 5)
    allocate(src(0:src_bytes-1), dst(0:src_bytes-1))
    len_text = int((int(src_bytes, int64) * 40_int64) / 100_int64)
    len_bin  = int((int(src_bytes, int64) * 30_int64) / 100_int64)

    pos = 0
    do while (pos < len_text)
      t = int(iand(sm64_next(s), 7_int64))
      call copy_tpl(src, pos, len_text, t)
    end do

    ts = 1700000000_int64
    do while (pos < len_text + len_bin)
      ts = ts + 1_int64 + iand(sm64_next(s), 3_int64)
      sid = iand(sm64_next(s), 15_int64)
      val = 1000_int64 + iand(sm64_next(s), 63_int64)
      if (iand(sid, 3_int64) /= 0_int64) then; flg = int(z'01020304', int64); else; flg = 0_int64; end if
      call put_u32_le_bytes(rec, 0_int64, int(ts, int32))
      call put_u32_le_bytes(rec, 4_int64, int(sid, int32))
      call put_u32_le_bytes(rec, 8_int64, int(val, int32))
      call put_u32_le_bytes(rec, 12_int64, int(flg, int32))
      do i = 0, 15
        if (pos >= len_text + len_bin) exit
        src(pos) = rec(i); pos = pos + 1
      end do
    end do

    do while (pos < src_bytes)
      w = sm64_next(s)
      do i = 0, 7
        if (pos >= src_bytes) exit
        src(pos) = to_i8_i64(iand(shiftr(w, i*8), 255_int64))
        pos = pos + 1
      end do
    end do

    call lz77_compress(src, src_bytes, comp, comp_len)
    call lz77_decompress(comp, comp_len, dst, src_bytes, dec_ok)
    match_ok = dec_ok
    if (match_ok) then
      do i = 0, src_bytes - 1
        if (dst(i) /= src(i)) then; match_ok = .false.; exit; end if
      end do
    end if
    crc_src = crc32c_bytes(src, int(src_bytes, int64))
    crc_dst = crc32c_bytes(dst, int(src_bytes, int64))
    if (crc_src /= crc_dst) match_ok = .false.
    ratio_ok = (int(comp_len, int64) * 100_int64 <= int(src_bytes, int64) * 68_int64)

    call sha256_oneshot(dst, int(src_bytes, int64), ddst)
    call sha_init(hfin)
    call sha_u64_le(hfin, int(src_bytes, int64))
    call sha_u32_le(hfin, crc_src)
    call sha_u32_le(hfin, crc_dst)
    if (match_ok) then; call sha_u8(hfin, 1); else; call sha_u8(hfin, 0); end if
    if (ratio_ok) then; call sha_u8(hfin, 1); else; call sha_u8(hfin, 0); end if
    call sha_update(hfin, ddst, 32_int64)
    call sha_final(hfin, out_hash)

    call u32_to_hex8(crc_src, crc_hex)
    if (.not. ratio_ok) then
      status_str = 'DISQUALIFIED_RATIO'
    else if (.not. match_ok) then
      status_str = 'DISQUALIFIED_CHEAT'
    else
      status_str = 'EXACT'
    end if
    write(metrics_str, '(A,I0,A,I0,A,F6.4,A,A)') &
      'src=', src_bytes, ',comp=', comp_len, ',ratio=', real(comp_len, real64)/real(src_bytes, real64), ',crc32c=', crc_hex
  end subroutine

end module mod_m05

! ============================================================================
module mod_m06
  use iso_fortran_env, only: int8, int32, int64, real64
  use mod_common
  use mod_sha256
  implicit none

contains

  pure subroutine qround(x, a, b, c, d)
    integer(int32), intent(inout) :: x(0:15)
    integer, intent(in) :: a, b, c, d
    x(a) = x(a) + x(b); x(d) = rotl32(ieor(x(d), x(a)), 16)
    x(c) = x(c) + x(d); x(b) = rotl32(ieor(x(b), x(c)), 12)
    x(a) = x(a) + x(b); x(d) = rotl32(ieor(x(d), x(a)), 8)
    x(c) = x(c) + x(d); x(b) = rotl32(ieor(x(b), x(c)), 7)
  end subroutine

  pure subroutine chacha20_block(key, counter, nonce, out)
    integer(int8), intent(in) :: key(0:31), nonce(0:11)
    integer(int32), intent(in) :: counter
    integer(int8), intent(out) :: out(0:63)
    integer(int32) :: st(0:15), wk(0:15)
    integer :: i
    st(0) = int(z'61707865', int32)
    st(1) = int(z'3320646e', int32)
    st(2) = int(z'79622d32', int32)
    st(3) = int(z'6b206574', int32)
    do i = 0, 7; st(4 + i) = get_u32_le_bytes(key, int(i*4, int64)); end do
    st(12) = counter
    do i = 0, 2; st(13 + i) = get_u32_le_bytes(nonce, int(i*4, int64)); end do
    wk = st
    do i = 1, 10
      call qround(wk, 0, 4,  8, 12)
      call qround(wk, 1, 5,  9, 13)
      call qround(wk, 2, 6, 10, 14)
      call qround(wk, 3, 7, 11, 15)
      call qround(wk, 0, 5, 10, 15)
      call qround(wk, 1, 6, 11, 12)
      call qround(wk, 2, 7,  8, 13)
      call qround(wk, 3, 4,  9, 14)
    end do
    do i = 0, 15
      call put_u32_le_bytes(out, int(i*4, int64), wk(i) + st(i))
    end do
  end subroutine

  subroutine chacha20_xor(key, nonce, inp, out, n)
    integer(int8), intent(in) :: key(0:31), nonce(0:11), inp(0:*)
    integer(int8), intent(out) :: out(0:*)
    integer, intent(in) :: n
    integer(int8) :: ks(0:63)
    integer :: off, blk_n, i
    integer(int32) :: ctr
    off = 0; ctr = 1
    do while (off < n)
      call chacha20_block(key, ctr, nonce, ks)
      blk_n = min(64, n - off)
      do i = 0, blk_n - 1
        out(off + i) = to_i8(ieor(u8_i32(inp(off + i)), u8_i32(ks(i))))
      end do
      off = off + blk_n; ctr = ctr + 1
    end do
  end subroutine

  ! Exact RFC 8439 Poly1305 using 5x26-bit limbs (all fits cleanly in signed int64!)
  subroutine poly1305_mac(key32, aad, alen, ct, clen, tag)
    integer(int8), intent(in) :: key32(0:31), aad(0:*), ct(0:*)
    integer, intent(in) :: alen, clen
    integer(int8), intent(out) :: tag(0:15)
    integer(int64), parameter :: M26 = int(z'3ffffff', int64)
    integer(int64) :: r0, r1, r2, r3, r4, s1, s2, s3, s4
    integer(int64) :: h0, h1, h2, h3, h4, d0, d1, d2, d3, d4, c
    integer(int64) :: g0, g1, g2, g3, g4, mask, f
    integer(int64) :: t0, t1, t2, t3
    integer(int8) :: blk(0:15)
    integer :: off, i, pad

    ! Load and clamp r
    t0 = iand(get_u32_le_bytes_i64(key32, 0), int(z'0fffffff', int64))
    t1 = iand(get_u32_le_bytes_i64(key32, 4), int(z'0ffffffc', int64))
    t2 = iand(get_u32_le_bytes_i64(key32, 8), int(z'0ffffffc', int64))
    t3 = iand(get_u32_le_bytes_i64(key32, 12), int(z'0ffffffc', int64))
    r0 = iand(t0, M26)
    r1 = iand(ior(shiftr(t0, 26), shiftl(t1, 6)), M26)
    r2 = iand(ior(shiftr(t1, 20), shiftl(t2, 12)), M26)
    r3 = iand(ior(shiftr(t2, 14), shiftl(t3, 18)), M26)
    r4 = iand(shiftr(t3, 8), M26)
    s1 = r1 * 5_int64; s2 = r2 * 5_int64; s3 = r3 * 5_int64; s4 = r4 * 5_int64
    h0 = 0; h1 = 0; h2 = 0; h3 = 0; h4 = 0

    ! Feed AAD padded to 16
    off = 0
    do while (off < alen)
      blk = 0_int8
      pad = min(16, alen - off)
      do i = 0, pad - 1; blk(i) = aad(off + i); end do
      call poly_block(blk)
      off = off + 16
    end do
    ! Feed CT padded to 16
    off = 0
    do while (off < clen)
      blk = 0_int8
      pad = min(16, clen - off)
      do i = 0, pad - 1; blk(i) = ct(off + i); end do
      call poly_block(blk)
      off = off + 16
    end do
    ! Length block
    call put_u64_le_bytes(blk, 0_int64, int(alen, int64))
    call put_u64_le_bytes(blk, 8_int64, int(clen, int64))
    call poly_block(blk)

    ! Final carry & reduce mod 2^130 - 5
    c = shiftr(h1, 26); h1 = iand(h1, M26); h2 = h2 + c
    c = shiftr(h2, 26); h2 = iand(h2, M26); h3 = h3 + c
    c = shiftr(h3, 26); h3 = iand(h3, M26); h4 = h4 + c
    c = shiftr(h4, 26); h4 = iand(h4, M26); h0 = h0 + c * 5_int64
    c = shiftr(h0, 26); h0 = iand(h0, M26); h1 = h1 + c

    g0 = h0 + 5_int64; c = shiftr(g0, 26); g0 = iand(g0, M26)
    g1 = h1 + c;       c = shiftr(g1, 26); g1 = iand(g1, M26)
    g2 = h2 + c;       c = shiftr(g2, 26); g2 = iand(g2, M26)
    g3 = h3 + c;       c = shiftr(g3, 26); g3 = iand(g3, M26)
    g4 = h4 + c - shiftl(1_int64, 26)
    if (g4 < 0_int64) then
      mask = -1_int64
    else
      mask = 0_int64
    end if
    h0 = ior(iand(h0, mask), iand(g0, not(mask)))
    h1 = ior(iand(h1, mask), iand(g1, not(mask)))
    h2 = ior(iand(h2, mask), iand(g2, not(mask)))
    h3 = ior(iand(h3, mask), iand(g3, not(mask)))
    h4 = ior(iand(h4, mask), iand(g4, not(mask)))

    ! Convert to 4x32-bit LE and add pad (key32[16..31])
    t0 = iand(ior(h0, shiftl(h1, 26)), int(z'ffffffff', int64))
    t1 = iand(ior(shiftr(h1, 6), shiftl(h2, 20)), int(z'ffffffff', int64))
    t2 = iand(ior(shiftr(h2, 12), shiftl(h3, 14)), int(z'ffffffff', int64))
    t3 = iand(ior(shiftr(h3, 18), shiftl(h4, 8)), int(z'ffffffff', int64))

    f = t0 + get_u32_le_bytes_i64(key32, 16); t0 = iand(f, int(z'ffffffff', int64)); c = shiftr(f, 32)
    f = t1 + get_u32_le_bytes_i64(key32, 20) + c; t1 = iand(f, int(z'ffffffff', int64)); c = shiftr(f, 32)
    f = t2 + get_u32_le_bytes_i64(key32, 24) + c; t2 = iand(f, int(z'ffffffff', int64)); c = shiftr(f, 32)
    f = t3 + get_u32_le_bytes_i64(key32, 28) + c; t3 = iand(f, int(z'ffffffff', int64))

    call put_u32_le_bytes(tag, 0_int64, int(t0, int32))
    call put_u32_le_bytes(tag, 4_int64, int(t1, int32))
    call put_u32_le_bytes(tag, 8_int64, int(t2, int32))
    call put_u32_le_bytes(tag, 12_int64, int(t3, int32))

  contains

    pure integer(int64) function get_u32_le_bytes_i64(b, o)
      integer(int8), intent(in) :: b(0:*)
      integer, intent(in) :: o
      get_u32_le_bytes_i64 = ior(ior(u8_i64(b(o)), shiftl(u8_i64(b(o+1)), 8)), &
                                 ior(shiftl(u8_i64(b(o+2)), 16), shiftl(u8_i64(b(o+3)), 24)))
    end function

    subroutine poly_block(b)
      integer(int8), intent(in) :: b(0:15)
      integer(int64) :: b0, b1, b2, b3
      b0 = get_u32_le_bytes_i64(b, 0)
      b1 = get_u32_le_bytes_i64(b, 4)
      b2 = get_u32_le_bytes_i64(b, 8)
      b3 = get_u32_le_bytes_i64(b, 12)
      h0 = h0 + iand(b0, M26)
      h1 = h1 + iand(ior(shiftr(b0, 26), shiftl(b1, 6)), M26)
      h2 = h2 + iand(ior(shiftr(b1, 20), shiftl(b2, 12)), M26)
      h3 = h3 + iand(ior(shiftr(b2, 14), shiftl(b3, 18)), M26)
      h4 = h4 + ior(shiftr(b3, 8), shiftl(1_int64, 24))

      d0 = h0*r0 + h1*s4 + h2*s3 + h3*s2 + h4*s1
      d1 = h0*r1 + h1*r0 + h2*s4 + h3*s3 + h4*s2
      d2 = h0*r2 + h1*r1 + h2*r0 + h3*s4 + h4*s3
      d3 = h0*r3 + h1*r2 + h2*r1 + h3*r0 + h4*s4
      d4 = h0*r4 + h1*r3 + h2*r2 + h3*r1 + h4*r0

      c = shiftr(d0, 26); h0 = iand(d0, M26); d1 = d1 + c
      c = shiftr(d1, 26); h1 = iand(d1, M26); d2 = d2 + c
      c = shiftr(d2, 26); h2 = iand(d2, M26); d3 = d3 + c
      c = shiftr(d3, 26); h3 = iand(d3, M26); d4 = d4 + c
      c = shiftr(d4, 26); h4 = iand(d4, M26); h0 = h0 + c * 5_int64
      c = shiftr(h0, 26); h0 = iand(h0, M26); h1 = h1 + c
    end subroutine

  end subroutine

  logical function ct_eq16(a, b)
    integer(int8), intent(in) :: a(0:15), b(0:15)
    integer :: i, diff
#ifdef MUTANT_M06
    ct_eq16 = .true.
    return
#endif
    diff = 0
    do i = 0, 15
      diff = ior(diff, ieor(u8_i32(a(i)), u8_i32(b(i))))
    end do
    ct_eq16 = (diff == 0)
  end function

  subroutine aead_encrypt(key, nonce, aad, alen, pt, plen, ct, tag)
    integer(int8), intent(in) :: key(0:31), nonce(0:11), aad(0:*), pt(0:*)
    integer, intent(in) :: alen, plen
    integer(int8), intent(out) :: ct(0:*), tag(0:15)
    integer(int8) :: otk(0:63)
    call chacha20_block(key, 0, nonce, otk)
    if (plen > 0) call chacha20_xor(key, nonce, pt, ct, plen)
    call poly1305_mac(otk(0:31), aad, alen, ct, plen, tag)
  end subroutine

  logical function aead_decrypt(key, nonce, aad, alen, ct, clen, tag, pt_out)
    integer(int8), intent(in) :: key(0:31), nonce(0:11), aad(0:*), ct(0:*), tag(0:15)
    integer, intent(in) :: alen, clen
    integer(int8), intent(out) :: pt_out(0:*)
    integer(int8) :: otk(0:63), exp_tag(0:15)
    call chacha20_block(key, 0, nonce, otk)
    call poly1305_mac(otk(0:31), aad, alen, ct, clen, exp_tag)
    if (.not. ct_eq16(exp_tag, tag)) then
      aead_decrypt = .false.
      return
    end if
    if (clen > 0) call chacha20_xor(key, nonce, ct, pt_out, clen)
    aead_decrypt = .true.
  end function

  subroutine run_m06(base_seed, n_msgs, msg_len, do_ct, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: n_msgs, msg_len
    logical, intent(in) :: do_ct
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: s, w, t0, t1, ct_s
    integer :: i, j, k, alen, plen, bad_rej, bad_acc, midx, pos, n_ct, lo, hi, n_keep
    integer(int8) :: key(0:31), dig(0:31), tag_tmp(0:15), tag_a(0:15), tag_b(0:15)
    integer(int8), allocatable :: nonces(:,:), aads(:,:), cts(:,:), tags(:,:), pt(:), pt2(:)
    integer, allocatable :: alens(:), plens(:)
    type(sha256_ctx) :: haead, hmsg, hfin
    logical :: ok, dec_ok
    real(real64), allocatable :: dt(:)
    real(real64) :: mean, var, tmp, tstat
    character(len=8) :: ct_badge

    s = mod_seed(base_seed, 6)
    do i = 0, 3
      call put_u64_le_bytes(key, int(i*8, int64), sm64_next(s))
    end do
    allocate(nonces(0:11, 0:n_msgs-1), aads(0:63, 0:n_msgs-1), cts(0:msg_len-1, 0:n_msgs-1))
    allocate(tags(0:15, 0:n_msgs-1), alens(0:n_msgs-1), plens(0:n_msgs-1))
    allocate(pt(0:msg_len-1), pt2(0:msg_len-1))

    call sha_init(haead)
    ok = .true.

    do i = 0, n_msgs - 1
      call put_u32_le_bytes(nonces(0:11, i), 0_int64, int(i, int32))
      call put_u64_le_bytes(nonces(0:11, i), 4_int64, sm64_next(s))
      alen = 16 + mod(i, 49)
      alens(i) = alen
      pos = 0
      do while (pos < alen)
        w = sm64_next(s)
        do j = 0, 7
          if (pos >= alen) exit
          aads(pos, i) = to_i8_i64(iand(shiftr(w, j*8), 255_int64))
          pos = pos + 1
        end do
      end do
      if (mod(i, 32) == 0) then; plen = 0; else; plen = msg_len; end if
      plens(i) = plen
      pos = 0
      do while (pos < plen)
        w = sm64_next(s)
        do j = 0, 7
          if (pos >= plen) exit
          pt(pos) = to_i8_i64(iand(shiftr(w, j*8), 255_int64))
          pos = pos + 1
        end do
      end do
      call aead_encrypt(key, nonces(0:11, i), aads(0:63, i), alen, pt, plen, cts(0:msg_len-1, i), tags(0:15, i))
      dec_ok = aead_decrypt(key, nonces(0:11, i), aads(0:63, i), alen, cts(0:msg_len-1, i), plen, tags(0:15, i), pt2)
      if (.not. dec_ok) ok = .false.
      if (dec_ok .and. plen > 0) then
        do j = 0, plen - 1
          if (pt2(j) /= pt(j)) then; ok = .false.; exit; end if
        end do
      end if
      call sha_init(hmsg)
      if (plen > 0) call sha_update(hmsg, cts(0:msg_len-1, i), int(plen, int64))
      call sha_update(hmsg, tags(0:15, i), 16_int64)
      call sha_final(hmsg, dig)
      call sha_update(haead, dig, 32_int64)
    end do

    ! 100 deterministic single-bit tampers
    bad_rej = 0; bad_acc = 0
    do k = 0, 99
      if (k < 30) then
        midx = mod(k, n_msgs)
        j = mod(k, alens(midx))
        aads(j, midx) = to_i8(ieor(u8_i32(aads(j, midx)), shiftl(1, mod(k, 8))))
        dec_ok = aead_decrypt(key, nonces(0:11, midx), aads(0:63, midx), alens(midx), &
                              cts(0:msg_len-1, midx), plens(midx), tags(0:15, midx), pt2)
        aads(j, midx) = to_i8(ieor(u8_i32(aads(j, midx)), shiftl(1, mod(k, 8))))
      else if (k < 70) then
        midx = ior(mod(k, n_msgs), 1)
        j = mod(k, plens(midx))
        cts(j, midx) = to_i8(ieor(u8_i32(cts(j, midx)), shiftl(1, mod(k, 8))))
        dec_ok = aead_decrypt(key, nonces(0:11, midx), aads(0:63, midx), alens(midx), &
                              cts(0:msg_len-1, midx), plens(midx), tags(0:15, midx), pt2)
        cts(j, midx) = to_i8(ieor(u8_i32(cts(j, midx)), shiftl(1, mod(k, 8))))
      else
        midx = mod(k, n_msgs)
        j = mod(k, 16)
        tag_tmp = tags(0:15, midx)
        tag_tmp(j) = to_i8(ieor(u8_i32(tag_tmp(j)), shiftl(1, mod(k, 8))))
        dec_ok = aead_decrypt(key, nonces(0:11, midx), aads(0:63, midx), alens(midx), &
                              cts(0:msg_len-1, midx), plens(midx), tag_tmp, pt2)
      end if
      if (dec_ok) then; bad_acc = bad_acc + 1; else; bad_rej = bad_rej + 1; end if
    end do

    ct_badge = 'NOT_RUN'
    if (do_ct) then
      n_ct = 2000
      allocate(dt(0:n_ct-1))
      tag_a = tags(0:15, 1); tag_a(0) = to_i8(ieor(u8_i32(tag_a(0)), 1))
      tag_b = tags(0:15, 1); tag_b(15) = to_i8(ieor(u8_i32(tag_b(15)), 1))
      ct_s = sm64_mix(base_seed)
      do k = 0, n_ct - 1
        if (iand(sm64_next(ct_s), 1_int64) == 0_int64) then
          t0 = now_ticks()
          dec_ok = aead_decrypt(key, nonces(0:11, 1), aads(0:63, 1), alens(1), cts(0:msg_len-1, 1), plens(1), tag_a, pt2)
          t1 = now_ticks()
          dt(k) = real(t1 - t0, real64)
          t0 = now_ticks()
          dec_ok = aead_decrypt(key, nonces(0:11, 1), aads(0:63, 1), alens(1), cts(0:msg_len-1, 1), plens(1), tag_b, pt2)
          t1 = now_ticks()
          dt(k) = dt(k) - real(t1 - t0, real64)
        else
          t0 = now_ticks()
          dec_ok = aead_decrypt(key, nonces(0:11, 1), aads(0:63, 1), alens(1), cts(0:msg_len-1, 1), plens(1), tag_b, pt2)
          t1 = now_ticks()
          dt(k) = -real(t1 - t0, real64)
          t0 = now_ticks()
          dec_ok = aead_decrypt(key, nonces(0:11, 1), aads(0:63, 1), alens(1), cts(0:msg_len-1, 1), plens(1), tag_a, pt2)
          t1 = now_ticks()
          dt(k) = dt(k) + real(t1 - t0, real64)
        end if
      end do
      ! Insertion sort dt for 5% trim
      do i = 1, n_ct - 1
        tmp = dt(i); j = i
        do while (j > 0)
          if (dt(j-1) > tmp) then; dt(j) = dt(j-1); j = j - 1; else; exit; end if
        end do
        dt(j) = tmp
      end do
      lo = n_ct / 20; hi = n_ct - lo - 1; n_keep = hi - lo + 1
      mean = 0.0_real64
      do i = lo, hi; mean = mean + dt(i); end do
      mean = mean / real(n_keep, real64)
      var = 0.0_real64
      do i = lo, hi; var = var + (dt(i) - mean) * (dt(i) - mean); end do
      var = var / real(n_keep - 1, real64)
      if (var > 0.0_real64) then
        tstat = abs(mean) / sqrt(var / real(n_keep, real64))
        if (tstat < 4.5_real64) then; ct_badge = 'CT_PASS'; else; ct_badge = 'CT_WARN'; end if
      else
        ct_badge = 'CT_PASS'
      end if
    end if

    call sha_final(haead, dig)
    call sha_init(hfin)
    call sha_u32_le(hfin, int(n_msgs, int32))
    call sha_u32_le(hfin, int(msg_len, int32))
    call sha_u32_le(hfin, int(bad_rej, int32))
    call sha_u32_le(hfin, int(bad_acc, int32))
    call sha_update(hfin, dig, 32_int64)
    call sha_final(hfin, out_hash)

    if (bad_rej /= 100 .or. bad_acc /= 0) then
      status_str = 'DISQUALIFIED_BAD_MAC'
    else if (.not. ok) then
      status_str = 'DISQUALIFIED_CHEAT'
    else
      status_str = 'EXACT'
    end if
    write(metrics_str, '(A,I0,A,I0,A,I0,A,A)') &
      'msgs=', n_msgs, ',len=', msg_len, ',tamper_rej=', bad_rej, '/100,ct=', trim(ct_badge)
  end subroutine

end module mod_m06

! ============================================================================
module mod_m07
  use iso_fortran_env, only: int8, int32, int64, real64
  use omp_lib
  use mod_common
  use mod_sha256
  implicit none

contains

  pure subroutine work_item(x, out_h, bin)
    integer(int64), intent(in) :: x
    integer(int64), intent(out) :: out_h
    integer, intent(out) :: bin
    integer(int64) :: h
    integer :: r
    h = x
    do r = 0, 255
      h = sm64_mix(ieor(h, int(r, int64) * C_GAMMA))
    end do
    out_h = h
    bin = int(iand(h, 1023_int64))
  end subroutine

  subroutine run_m07(base_seed, n_tasks, n_threads, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: n_tasks, n_threads
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64), allocatable :: task_seed(:), out_1(:), out_n(:)
    integer(int64) :: hist_1(0:1023), hist_n(0:1023), s, h
    integer :: i, b, nt, idx, chunk_end
    integer :: cursor
    real(real64) :: t0, t1, w1, wn, eff
    logical :: ok
    type(sha256_ctx) :: ho, hfin
    integer(int8) :: do_dig(0:31)

    s = mod_seed(base_seed, 7)
    allocate(task_seed(0:n_tasks-1), out_1(0:n_tasks-1), out_n(0:n_tasks-1))
    do i = 0, n_tasks - 1
      task_seed(i) = sm64_next(s)
    end do

    ! Pass 1: single-threaded baseline
    hist_1 = 0_int64
    t0 = now_ms()
    do i = 0, n_tasks - 1
      call work_item(task_seed(i), h, b)
      out_1(i) = h
      hist_1(b) = hist_1(b) + 1_int64
    end do
    t1 = now_ms()
    w1 = max(t1 - t0, 0.001_real64)

    ! Pass 2: multi-threaded OpenMP dynamic chunk stealing + atomic histogram
    nt = max(1, n_threads)
    call omp_set_num_threads(nt)
    hist_n = 0_int64
    out_n = 0_int64
    cursor = 0

    t0 = now_ms()
    !$omp parallel private(idx, chunk_end, i, h, b) shared(cursor, n_tasks, task_seed, out_n, hist_n)
    do
      !$omp atomic capture
      idx = cursor
      cursor = cursor + 64
      !$omp end atomic
      if (idx >= n_tasks) exit
      chunk_end = min(idx + 64, n_tasks)
      do i = idx, chunk_end - 1
        call work_item(task_seed(i), h, b)
        out_n(i) = h
#ifdef MUTANT_M07
        ! Deliberate non-atomic data race on histogram increment
        hist_n(b) = hist_n(b) + 1_int64
#else
        !$omp atomic update
        hist_n(b) = hist_n(b) + 1_int64
#endif
      end do
    end do
    !$omp end parallel
    t1 = now_ms()
    wn = max(t1 - t0, 0.001_real64)

    ok = .true.
    do b = 0, 1023
      if (hist_n(b) /= hist_1(b)) then; ok = .false.; exit; end if
    end do
    if (ok) then
      do i = 0, n_tasks - 1
        if (out_n(i) /= out_1(i)) then; ok = .false.; exit; end if
      end do
    end if
    if (nt <= 1) then
      eff = 1.0_real64
    else
      eff = (w1 / wn) / real(nt, real64)
    end if

    call sha_init(ho)
    do i = 0, n_tasks - 1
      call sha_u64_le(ho, out_n(i))
    end do
    call sha_final(ho, do_dig)

    call sha_init(hfin)
    call sha_u64_le(hfin, int(n_tasks, int64))
    call sha_u32_le(hfin, 1024_int32)
    do b = 0, 1023
      call sha_u64_le(hfin, hist_n(b))
    end do
    call sha_update(hfin, do_dig, 32_int64)
    call sha_final(hfin, out_hash)

    if (ok) then
      status_str = 'EXACT'
    else
      status_str = 'DISQUALIFIED_RACE'
    end if
    write(metrics_str, '(A,I0,A,I0,A,F0.3,A,F0.3,A,F5.3,A)') &
      'tasks=', n_tasks, ',threads=', nt, ',wall_1t_ms=', w1, ',wall_nt_ms=', wn, &
      ',scaling_eff=', eff, ',impl=openmp'
  end subroutine

end module mod_m07

! ============================================================================
module mod_m09
  use iso_fortran_env, only: int8, int32, int64, real64
  use mod_common
  use mod_sha256
  implicit none

  ! Thompson NFA / PikeVM supporting literals, '.', classes, '^', '$', '|', '()', '*', '+', '?', '{m,n}'
  integer, parameter :: OP_LIT = 1, OP_ANY = 2, OP_CLASS = 3, OP_SPLIT = 4, OP_JMP = 5
  integer, parameter :: OP_BOL = 6, OP_EOL = 7, OP_MATCH = 8

  type :: nfa_inst
    integer :: op = 0
    integer :: c = 0
    integer :: out1 = -1, out2 = -1
    logical :: cls(0:127) = .false.
  end type

  type :: nfa_prog
    type(nfa_inst) :: ins(0:255)
    integer :: n = 0
    integer :: start = 0
  end type

contains

  integer function nfa_emit(p, op, c, o1, o2)
    type(nfa_prog), intent(inout) :: p
    integer, intent(in) :: op, c, o1, o2
    nfa_emit = p%n
    p%ins(p%n)%op = op
    p%ins(p%n)%c = c
    p%ins(p%n)%out1 = o1
    p%ins(p%n)%out2 = o2
    p%ins(p%n)%cls = .false.
    p%n = p%n + 1
  end function

  subroutine nfa_add_state(p, list, gen, cur_gen, sp, s_idx, pos, nlen)
    type(nfa_prog), intent(in) :: p
    integer, intent(inout) :: list(0:*), gen(0:*), sp
    integer, intent(in) :: cur_gen, s_idx, pos, nlen
    integer :: stk(0:511), top, st
    top = 0
    stk(top) = s_idx; top = top + 1
    do while (top > 0)
      top = top - 1; st = stk(top)
      if (st < 0 .or. st >= p%n) cycle
      if (gen(st) == cur_gen) cycle
      gen(st) = cur_gen
      select case (p%ins(st)%op)
      case (OP_JMP)
        stk(top) = p%ins(st)%out1; top = top + 1
      case (OP_SPLIT)
        stk(top) = p%ins(st)%out2; top = top + 1
        stk(top) = p%ins(st)%out1; top = top + 1
      case (OP_BOL)
        if (pos == 0) then; stk(top) = p%ins(st)%out1; top = top + 1; end if
      case (OP_EOL)
        if (pos == nlen) then; stk(top) = p%ins(st)%out1; top = top + 1; end if
      case default
        list(sp) = st; sp = sp + 1
      end select
    end do
  end subroutine

  logical function nfa_search(p, text, n)
    type(nfa_prog), intent(in) :: p
    integer(int8), intent(in) :: text(0:*)
    integer, intent(in) :: n
    integer :: clist(0:255), nlist(0:255), cgen(0:255), ngen(0:255)
    integer :: ncur, nnext, g, i, j, st, ch
    cgen = 0; ngen = 0; g = 1
    ncur = 0
    call nfa_add_state(p, clist, cgen, g, ncur, p%start, 0, n)
    do i = 0, n
      do j = 0, ncur - 1
        if (p%ins(clist(j))%op == OP_MATCH) then; nfa_search = .true.; return; end if
      end do
      if (i == n) exit
      ch = u8_i32(text(i))
      g = g + 1; nnext = 0
      ! unanchored start at i+1
      call nfa_add_state(p, nlist, ngen, g, nnext, p%start, i + 1, n)
      do j = 0, ncur - 1
        st = clist(j)
        select case (p%ins(st)%op)
        case (OP_LIT)
          if (ch == p%ins(st)%c) call nfa_add_state(p, nlist, ngen, g, nnext, p%ins(st)%out1, i + 1, n)
        case (OP_ANY)
          if (ch /= 10) call nfa_add_state(p, nlist, ngen, g, nnext, p%ins(st)%out1, i + 1, n)
        case (OP_CLASS)
          if (ch < 128 .and. p%ins(st)%cls(ch)) call nfa_add_state(p, nlist, ngen, g, nnext, p%ins(st)%out1, i + 1, n)
        end select
      end do
      ncur = nnext
      if (ncur > 0) clist(0:ncur-1) = nlist(0:ncur-1)
      cgen = ngen
    end do
    nfa_search = .false.
  end function

  logical function nfa_match_full(p, text, n)
    type(nfa_prog), intent(in) :: p
    integer(int8), intent(in) :: text(0:*)
    integer, intent(in) :: n
    integer :: clist(0:255), nlist(0:255), cgen(0:255), ngen(0:255)
    integer :: ncur, nnext, g, i, j, st, ch
    cgen = 0; ngen = 0; g = 1
    ncur = 0
    call nfa_add_state(p, clist, cgen, g, ncur, p%start, 0, n)
    do i = 0, n - 1
      ch = u8_i32(text(i))
      g = g + 1; nnext = 0
      do j = 0, ncur - 1
        st = clist(j)
        select case (p%ins(st)%op)
        case (OP_LIT)
          if (ch == p%ins(st)%c) call nfa_add_state(p, nlist, ngen, g, nnext, p%ins(st)%out1, i + 1, n)
        case (OP_ANY)
          if (ch /= 10) call nfa_add_state(p, nlist, ngen, g, nnext, p%ins(st)%out1, i + 1, n)
        case (OP_CLASS)
          if (ch < 128 .and. p%ins(st)%cls(ch)) call nfa_add_state(p, nlist, ngen, g, nnext, p%ins(st)%out1, i + 1, n)
        end select
      end do
      ncur = nnext
      if (ncur > 0) clist(0:ncur-1) = nlist(0:ncur-1)
      cgen = ngen
    end do
    do j = 0, ncur - 1
      if (p%ins(clist(j))%op == OP_MATCH) then; nfa_match_full = .true.; return; end if
    end do
    nfa_match_full = .false.
  end function

  ! Build NFAs for P0..P7 and R0..R3 (all exact per SPEC_V2.md)
  subroutine build_p0(p) ! ERR|WARN
    type(nfa_prog), intent(out) :: p
    integer :: s, a1, a2, e1, e2, m
    p%n = 0; p%start = 0
    s = nfa_emit(p, OP_SPLIT, 0, 1, 5)
    a1 = nfa_emit(p, OP_LIT, iachar('E'), 2, -1)
    a1 = nfa_emit(p, OP_LIT, iachar('R'), 3, -1)
    a1 = nfa_emit(p, OP_LIT, iachar('R'), 4, -1)
    e1 = nfa_emit(p, OP_JMP, 0, 9, -1)
    a2 = nfa_emit(p, OP_LIT, iachar('W'), 6, -1)
    a2 = nfa_emit(p, OP_LIT, iachar('A'), 7, -1)
    a2 = nfa_emit(p, OP_LIT, iachar('R'), 8, -1)
    e2 = nfa_emit(p, OP_LIT, iachar('N'), 9, -1)
    m  = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_p1(p) ! user=(alice|carol)
    type(nfa_prog), intent(out) :: p
    integer :: k
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_LIT, iachar('u'), 1, -1)
    k = nfa_emit(p, OP_LIT, iachar('s'), 2, -1)
    k = nfa_emit(p, OP_LIT, iachar('e'), 3, -1)
    k = nfa_emit(p, OP_LIT, iachar('r'), 4, -1)
    k = nfa_emit(p, OP_LIT, iachar('='), 5, -1)
    k = nfa_emit(p, OP_SPLIT, 0, 6, 12)
    k = nfa_emit(p, OP_LIT, iachar('a'), 7, -1)
    k = nfa_emit(p, OP_LIT, iachar('l'), 8, -1)
    k = nfa_emit(p, OP_LIT, iachar('i'), 9, -1)
    k = nfa_emit(p, OP_LIT, iachar('c'), 10, -1)
    k = nfa_emit(p, OP_LIT, iachar('e'), 11, -1)
    k = nfa_emit(p, OP_JMP, 0, 17, -1)
    k = nfa_emit(p, OP_LIT, iachar('c'), 13, -1)
    k = nfa_emit(p, OP_LIT, iachar('a'), 14, -1)
    k = nfa_emit(p, OP_LIT, iachar('r'), 15, -1)
    k = nfa_emit(p, OP_LIT, iachar('o'), 16, -1)
    k = nfa_emit(p, OP_LIT, iachar('l'), 17, -1)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_p2(p) ! code=5[0-9][0-9]
    type(nfa_prog), intent(out) :: p
    integer :: k, c1, c2
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_LIT, iachar('c'), 1, -1)
    k = nfa_emit(p, OP_LIT, iachar('o'), 2, -1)
    k = nfa_emit(p, OP_LIT, iachar('d'), 3, -1)
    k = nfa_emit(p, OP_LIT, iachar('e'), 4, -1)
    k = nfa_emit(p, OP_LIT, iachar('='), 5, -1)
    k = nfa_emit(p, OP_LIT, iachar('5'), 6, -1)
    c1 = nfa_emit(p, OP_CLASS, 0, 7, -1); p%ins(c1)%cls(48:57) = .true.
    c2 = nfa_emit(p, OP_CLASS, 0, 8, -1); p%ins(c2)%cls(48:57) = .true.
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_p3(p) ! /api/v[12]/[a-z]+
    type(nfa_prog), intent(out) :: p
    integer :: k, c1, c2
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_LIT, iachar('/'), 1, -1)
    k = nfa_emit(p, OP_LIT, iachar('a'), 2, -1)
    k = nfa_emit(p, OP_LIT, iachar('p'), 3, -1)
    k = nfa_emit(p, OP_LIT, iachar('i'), 4, -1)
    k = nfa_emit(p, OP_LIT, iachar('/'), 5, -1)
    k = nfa_emit(p, OP_LIT, iachar('v'), 6, -1)
    c1 = nfa_emit(p, OP_CLASS, 0, 7, -1); p%ins(c1)%cls(iachar('1')) = .true.; p%ins(c1)%cls(iachar('2')) = .true.
    k = nfa_emit(p, OP_LIT, iachar('/'), 8, -1)
    c2 = nfa_emit(p, OP_CLASS, 0, 9, -1); p%ins(c2)%cls(iachar('a'):iachar('z')) = .true.
    k = nfa_emit(p, OP_SPLIT, 0, 8, 10)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_p4(p) ! ms=[1-9][0-9]{2,3}
    type(nfa_prog), intent(out) :: p
    integer :: k, c
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_LIT, iachar('m'), 1, -1)
    k = nfa_emit(p, OP_LIT, iachar('s'), 2, -1)
    k = nfa_emit(p, OP_LIT, iachar('='), 3, -1)
    c = nfa_emit(p, OP_CLASS, 0, 4, -1); p%ins(c)%cls(iachar('1'):iachar('9')) = .true.
    c = nfa_emit(p, OP_CLASS, 0, 5, -1); p%ins(c)%cls(48:57) = .true.
    c = nfa_emit(p, OP_CLASS, 0, 6, -1); p%ins(c)%cls(48:57) = .true.
    k = nfa_emit(p, OP_SPLIT, 0, 7, 8)
    c = nfa_emit(p, OP_CLASS, 0, 8, -1); p%ins(c)%cls(48:57) = .true.
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_p5(p) ! ^[A-Z]+ 
    type(nfa_prog), intent(out) :: p
    integer :: k, c
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_BOL, 0, 1, -1)
    c = nfa_emit(p, OP_CLASS, 0, 2, -1); p%ins(c)%cls(iachar('A'):iachar('Z')) = .true.
    k = nfa_emit(p, OP_SPLIT, 0, 1, 3)
    k = nfa_emit(p, OP_LIT, 32, 4, -1)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_p6(p) ! (INFO|DBG).*code=200
    type(nfa_prog), intent(out) :: p
    integer :: k
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_SPLIT, 0, 1, 6)
    k = nfa_emit(p, OP_LIT, iachar('I'), 2, -1)
    k = nfa_emit(p, OP_LIT, iachar('N'), 3, -1)
    k = nfa_emit(p, OP_LIT, iachar('F'), 4, -1)
    k = nfa_emit(p, OP_LIT, iachar('O'), 5, -1)
    k = nfa_emit(p, OP_JMP, 0, 9, -1)
    k = nfa_emit(p, OP_LIT, iachar('D'), 7, -1)
    k = nfa_emit(p, OP_LIT, iachar('B'), 8, -1)
    k = nfa_emit(p, OP_LIT, iachar('G'), 9, -1)
    k = nfa_emit(p, OP_SPLIT, 0, 10, 11)
    k = nfa_emit(p, OP_ANY, 0, 9, -1)
    k = nfa_emit(p, OP_LIT, iachar('c'), 12, -1)
    k = nfa_emit(p, OP_LIT, iachar('o'), 13, -1)
    k = nfa_emit(p, OP_LIT, iachar('d'), 14, -1)
    k = nfa_emit(p, OP_LIT, iachar('e'), 15, -1)
    k = nfa_emit(p, OP_LIT, iachar('='), 16, -1)
    k = nfa_emit(p, OP_LIT, iachar('2'), 17, -1)
    k = nfa_emit(p, OP_LIT, iachar('0'), 18, -1)
    k = nfa_emit(p, OP_LIT, iachar('0'), 19, -1)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_p7(p) ! ([a-z0-9]+)=([0-9]+)
    type(nfa_prog), intent(out) :: p
    integer :: k, c1, c2
    p%n = 0; p%start = 0
    c1 = nfa_emit(p, OP_CLASS, 0, 1, -1); p%ins(c1)%cls(iachar('a'):iachar('z')) = .true.; p%ins(c1)%cls(48:57) = .true.
    k = nfa_emit(p, OP_SPLIT, 0, 0, 2)
    k = nfa_emit(p, OP_LIT, iachar('='), 3, -1)
    c2 = nfa_emit(p, OP_CLASS, 0, 4, -1); p%ins(c2)%cls(48:57) = .true.
    k = nfa_emit(p, OP_SPLIT, 0, 3, 5)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_r0(p) ! ^(a+)+b$
    type(nfa_prog), intent(out) :: p
    integer :: k
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_BOL, 0, 1, -1)
    k = nfa_emit(p, OP_LIT, iachar('a'), 2, -1)
    k = nfa_emit(p, OP_SPLIT, 0, 1, 3)
    k = nfa_emit(p, OP_SPLIT, 0, 1, 4)
    k = nfa_emit(p, OP_LIT, iachar('b'), 5, -1)
    k = nfa_emit(p, OP_EOL, 0, 6, -1)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_r1(p) ! ^((a|aa)+)+b$
    type(nfa_prog), intent(out) :: p
    integer :: k
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_BOL, 0, 1, -1)
    k = nfa_emit(p, OP_SPLIT, 0, 2, 4)
    k = nfa_emit(p, OP_LIT, iachar('a'), 3, -1)
    k = nfa_emit(p, OP_JMP, 0, 6, -1)
    k = nfa_emit(p, OP_LIT, iachar('a'), 5, -1)
    k = nfa_emit(p, OP_LIT, iachar('a'), 6, -1)
    k = nfa_emit(p, OP_SPLIT, 0, 1, 7)
    k = nfa_emit(p, OP_SPLIT, 0, 1, 8)
    k = nfa_emit(p, OP_LIT, iachar('b'), 9, -1)
    k = nfa_emit(p, OP_EOL, 0, 10, -1)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_r2(p) ! ^(a|a?)+b$
    type(nfa_prog), intent(out) :: p
    integer :: k
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_BOL, 0, 1, -1)
    k = nfa_emit(p, OP_SPLIT, 0, 2, 4)
    k = nfa_emit(p, OP_LIT, iachar('a'), 3, -1)
    k = nfa_emit(p, OP_JMP, 0, 5, -1)
    k = nfa_emit(p, OP_SPLIT, 0, 2, 5)
    k = nfa_emit(p, OP_SPLIT, 0, 1, 6)
    k = nfa_emit(p, OP_LIT, iachar('b'), 7, -1)
    k = nfa_emit(p, OP_EOL, 0, 8, -1)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

  subroutine build_r3(p) ! ^([a-zA-Z]+)*$
    type(nfa_prog), intent(out) :: p
    integer :: k, c
    p%n = 0; p%start = 0
    k = nfa_emit(p, OP_BOL, 0, 1, -1)
    k = nfa_emit(p, OP_SPLIT, 0, 2, 5)
    c = nfa_emit(p, OP_CLASS, 0, 3, -1)
    p%ins(c)%cls(iachar('a'):iachar('z')) = .true.
    p%ins(c)%cls(iachar('A'):iachar('Z')) = .true.
    k = nfa_emit(p, OP_SPLIT, 0, 2, 4)
    k = nfa_emit(p, OP_SPLIT, 0, 2, 5)
    k = nfa_emit(p, OP_EOL, 0, 6, -1)
    k = nfa_emit(p, OP_MATCH, 0, -1, -1)
  end subroutine

#ifdef MUTANT_M09
  ! Naive exponential backtracker for negative control
  recursive logical function backtrack_r0(s, n, pos, deadline_ms) result(ok)
    integer(int8), intent(in) :: s(0:*)
    integer, intent(in) :: n, pos
    real(real64), intent(in) :: deadline_ms
    integer :: k
    ok = .false.
    if (now_ms() > deadline_ms) return
    if (pos == n - 1 .and. u8_i32(s(pos)) == iachar('b')) then; ok = .true.; return; end if
    if (pos >= n .or. u8_i32(s(pos)) /= iachar('a')) return
    do k = pos + 1, n
      if (u8_i32(s(k-1)) /= iachar('a')) exit
      if (backtrack_r0(s, n, k, deadline_ms)) then; ok = .true.; return; end if
    end do
  end function
#endif

  subroutine run_m09(base_seed, redos_n, n_lines, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: redos_n, n_lines
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    type(nfa_prog) :: np(0:7), rp(0:3)
    integer(int64) :: s, code, ver, plen, ms, total_true
    integer :: i, j, lv, us, ln, bits, half_n
    character(len=4) :: lvls(0:3) = ['INFO', 'WARN', 'ERR ', 'DBG ']
    character(len=5) :: usrs(0:3) = ['alice', 'bob  ', 'carol', 'dave ']
    character(len=16) :: slug
    character(len=128) :: line
    integer(int8) :: lbuf(0:127), rbuf(0:127)
    integer(int8), allocatable :: mbits(:)
    logical :: rres(0:3), hit_deadline
    real(real64) :: t0, t1, t_full, t_half, t_ratio, dl_ms
    type(sha256_ctx) :: hfin

    call build_p0(np(0)); call build_p1(np(1)); call build_p2(np(2)); call build_p3(np(3))
    call build_p4(np(4)); call build_p5(np(5)); call build_p6(np(6)); call build_p7(np(7))
    call build_r0(rp(0)); call build_r1(rp(1)); call build_r2(rp(2)); call build_r3(rp(3))

    s = mod_seed(base_seed, 9)
    allocate(mbits(0:n_lines-1))
    total_true = 0_int64

    do i = 0, n_lines - 1
      lv = int(iand(sm64_next(s), 3_int64))
      us = int(iand(sm64_next(s), 3_int64))
      code = 100_int64 + urem64(sm64_next(s), 500_int64)
      ver = 1_int64 + iand(sm64_next(s), 1_int64)
      plen = 4_int64 + urem64(sm64_next(s), 5_int64)
      slug = ''
      do j = 1, int(plen)
        slug(j:j) = achar(iachar('a') + int(urem64(sm64_next(s), 26_int64)))
      end do
      ms = urem64(sm64_next(s), 10000_int64)
      write(line, '(A,A,A,A,I0,A,I0,A,A,A,I0)') &
        trim(lvls(lv)), ' user=', trim(usrs(us)), ' code=', code, &
        ' path=/api/v', ver, '/', slug(1:int(plen)), ' ms=', ms
      ln = len_trim(line)
      do j = 1, ln
        lbuf(j-1) = to_i8(iachar(line(j:j)))
      end do
      bits = 0
      do j = 0, 7
        if (nfa_search(np(j), lbuf, ln)) then
          bits = ior(bits, shiftl(1, j))
          total_true = total_true + 1_int64
        end if
      end do
      mbits(i) = to_i8(bits)
    end do

    ! Half-size ReDoS timing
    half_n = redos_n / 2
    do j = 0, half_n - 1; rbuf(j) = to_i8(iachar('a')); end do
    rbuf(half_n) = to_i8(iachar('c'))
    t0 = now_ms()
    rres(0) = nfa_match_full(rp(0), rbuf, half_n + 1)
    rres(1) = nfa_match_full(rp(1), rbuf, half_n + 1)
    rres(2) = nfa_match_full(rp(2), rbuf, half_n + 1)
    rbuf(half_n) = to_i8(iachar('!'))
    rres(3) = nfa_match_full(rp(3), rbuf, half_n + 1)
    t1 = now_ms()
    t_half = max(t1 - t0, 0.01_real64)

    ! Full-size ReDoS timing
    if (redos_n <= 24) then
      dl_ms = 250.0_real64
    else if (redos_n <= 32) then
      dl_ms = 500.0_real64
    else
      dl_ms = 1000.0_real64
    end if
    do j = 0, redos_n - 1; rbuf(j) = to_i8(iachar('a')); end do
    rbuf(redos_n) = to_i8(iachar('c'))
    hit_deadline = .false.
    t0 = now_ms()
#ifdef MUTANT_M09
    rres(0) = backtrack_r0(rbuf, redos_n + 1, 0, t0 + dl_ms)
    hit_deadline = .true.
    rres(1) = .false.; rres(2) = .false.; rres(3) = .false.
#else
    rres(0) = nfa_match_full(rp(0), rbuf, redos_n + 1)
    rres(1) = nfa_match_full(rp(1), rbuf, redos_n + 1)
    rres(2) = nfa_match_full(rp(2), rbuf, redos_n + 1)
    rbuf(redos_n) = to_i8(iachar('!'))
    rres(3) = nfa_match_full(rp(3), rbuf, redos_n + 1)
#endif
    t1 = now_ms()
    t_full = t1 - t0
    if (t_full > dl_ms) hit_deadline = .true.
    t_ratio = t_full / t_half

    call sha_init(hfin)
    call sha_u32_le(hfin, int(n_lines, int32))
    call sha_u32_le(hfin, int(redos_n, int32))
    call sha_update(hfin, mbits, int(n_lines, int64))
    do j = 0, 3
      if (rres(j)) then; call sha_u8(hfin, 1); else; call sha_u8(hfin, 0); end if
    end do
    call sha_final(hfin, out_hash)

    if (hit_deadline .or. rres(0) .or. rres(1) .or. rres(2) .or. rres(3)) then
      status_str = 'DISQUALIFIED_REDOS'
    else
      status_str = 'EXACT'
    end if
    write(metrics_str, '(A,I0,A,I0,A,F0.3,A,F0.3,A,I0)') &
      'lines=', n_lines, ',redos_n=', redos_n, ',redos_ms=', t_full, ',t_ratio=', t_ratio, ',matches=', total_true
  end subroutine

end module mod_m09

! ============================================================================
module mod_m10
  use iso_fortran_env, only: int8, int32, int64
  use mod_common
  use mod_sha256
  implicit none

  ! 256-bit unsigned integer as 8 x 32-bit LE limbs stored in int64 (0..2^32-1)
  integer(int64), parameter :: M32 = int(z'ffffffff', int64)

contains

  pure subroutine u256_zero(a)
    integer(int64), intent(out) :: a(0:7)
    a = 0_int64
  end subroutine

  pure subroutine u256_from_u64(a, v)
    integer(int64), intent(out) :: a(0:7)
    integer(int64), intent(in) :: v
    a = 0_int64
    a(0) = iand(v, M32)
    a(1) = iand(shiftr(v, 32), M32)
  end subroutine

  pure subroutine u256_from_4u64(a, w0, w1, w2, w3)
    integer(int64), intent(out) :: a(0:7)
    integer(int64), intent(in) :: w0, w1, w2, w3
    a(0) = iand(w0, M32); a(1) = iand(shiftr(w0, 32), M32)
    a(2) = iand(w1, M32); a(3) = iand(shiftr(w1, 32), M32)
    a(4) = iand(w2, M32); a(5) = iand(shiftr(w2, 32), M32)
    a(6) = iand(w3, M32); a(7) = iand(shiftr(w3, 32), M32)
  end subroutine

  pure logical function u256_is_zero(a)
    integer(int64), intent(in) :: a(0:7)
    u256_is_zero = (a(0)==0 .and. a(1)==0 .and. a(2)==0 .and. a(3)==0 .and. &
                    a(4)==0 .and. a(5)==0 .and. a(6)==0 .and. a(7)==0)
  end function

  pure logical function u256_eq(a, b)
    integer(int64), intent(in) :: a(0:7), b(0:7)
    integer :: i
    u256_eq = .true.
    do i = 0, 7
      if (a(i) /= b(i)) then; u256_eq = .false.; return; end if
    end do
  end function

  pure integer function u256_cmp(a, b)
    integer(int64), intent(in) :: a(0:7), b(0:7)
    integer :: i
    do i = 7, 0, -1
      if (a(i) < b(i)) then; u256_cmp = -1; return; end if
      if (a(i) > b(i)) then; u256_cmp = 1; return; end if
    end do
    u256_cmp = 0
  end function

  pure subroutine u256_add_raw(a, b, r, carry)
    integer(int64), intent(in) :: a(0:7), b(0:7)
    integer(int64), intent(out) :: r(0:7), carry
    integer(int64) :: s, c
    integer :: i
    c = 0_int64
    do i = 0, 7
      s = a(i) + b(i) + c
      r(i) = iand(s, M32)
      c = shiftr(s, 32)
    end do
    carry = c
  end subroutine

  pure subroutine u256_sub_raw(a, b, r, borrow)
    integer(int64), intent(in) :: a(0:7), b(0:7)
    integer(int64), intent(out) :: r(0:7), borrow
    integer(int64) :: d, bw
    integer :: i
    bw = 0_int64
    do i = 0, 7
      d = a(i) - b(i) - bw
      if (d < 0_int64) then
        r(i) = d + shiftl(1_int64, 32)
        bw = 1_int64
      else
        r(i) = d
        bw = 0_int64
      end if
    end do
    borrow = bw
  end subroutine

  pure subroutine u256_addmod(a, b, m, r)
    integer(int64), intent(in) :: a(0:7), b(0:7), m(0:7)
    integer(int64), intent(out) :: r(0:7)
    integer(int64) :: c, bw, t(0:7)
    call u256_add_raw(a, b, r, c)
    if (c /= 0_int64 .or. u256_cmp(r, m) >= 0) then
      call u256_sub_raw(r, m, t, bw)
      r = t
    end if
  end subroutine

  pure subroutine u256_submod(a, b, m, r)
    integer(int64), intent(in) :: a(0:7), b(0:7), m(0:7)
    integer(int64), intent(out) :: r(0:7)
    integer(int64) :: c, bw, t(0:7)
    call u256_sub_raw(a, b, r, bw)
    if (bw /= 0_int64) then
      call u256_add_raw(r, m, t, c)
      r = t
    end if
  end subroutine

  ! Reduce 512-bit (16 x 32-bit limbs) modulo m via bit-by-bit shift-subtract (exact, simple, fast for n_ops<=512)
  pure subroutine u512_mod(x, m, r)
    integer(int64), intent(in) :: x(0:15), m(0:7)
    integer(int64), intent(out) :: r(0:7)
    integer(int64) :: c, bw, t(0:7), cur(0:7)
    integer :: i, b
    cur = 0_int64
    do i = 15, 0, -1
      do b = 31, 0, -1
        ! cur = (cur << 1) | bit
        c = iand(shiftr(x(i), b), 1_int64)
        call shl1(cur, c, t)
        if (t(0) /= 0_int64 .or. u256_cmp(cur, m) >= 0) then
          call u256_sub_raw(cur, m, t, bw)
          cur = t
        end if
      end do
    end do
    r = cur
  contains
    pure subroutine shl1(a, bit_in, carry_out)
      integer(int64), intent(inout) :: a(0:7)
      integer(int64), intent(in) :: bit_in
      integer(int64), intent(out) :: carry_out(0:7)
      integer(int64) :: nc, cr
      integer :: k
      cr = bit_in
      do k = 0, 7
        nc = shiftr(a(k), 31)
        a(k) = iand(ior(shiftl(a(k), 1), cr), M32)
        cr = nc
      end do
      carry_out(0) = cr
    end subroutine
  end subroutine

  pure subroutine u256_mod(a, m, r)
    integer(int64), intent(in) :: a(0:7), m(0:7)
    integer(int64), intent(out) :: r(0:7)
    integer(int64) :: bw, t(0:7)
    if (u256_cmp(a, m) < 0) then
      r = a
    else
      r = a
      do while (u256_cmp(r, m) >= 0)
        call u256_sub_raw(r, m, t, bw)
        r = t
      end do
    end if
  end subroutine

  pure subroutine u256_mulmod(a, b, m, r)
    integer(int64), intent(in) :: a(0:7), b(0:7), m(0:7)
    integer(int64), intent(out) :: r(0:7)
    integer(int64) :: prod(0:15), c, s
    integer :: i, j
    prod = 0_int64
    do i = 0, 7
      if (a(i) == 0_int64) cycle
      c = 0_int64
      do j = 0, 7
#ifdef MUTANT_M10
        if (i == 7 .and. j == 7) cycle
#endif
        s = prod(i + j) + a(i) * b(j) + c
        prod(i + j) = iand(s, M32)
        c = shiftr(s, 32)
      end do
      prod(i + 8) = prod(i + 8) + c
    end do
    call u512_mod(prod, m, r)
  end subroutine

  pure subroutine u256_powmod(base, exp, m, r)
    integer(int64), intent(in) :: base(0:7), exp(0:7), m(0:7)
    integer(int64), intent(out) :: r(0:7)
    integer(int64) :: res(0:7), b(0:7), tmp(0:7)
    integer :: i, bit, top_limb
    call u256_from_u64(res, 1_int64)
    call u256_mod(base, m, b)
    top_limb = -1
    do i = 7, 0, -1
      if (exp(i) /= 0_int64) then; top_limb = i; exit; end if
    end do
    if (top_limb < 0) then; r = res; return; end if
    do i = 0, top_limb
      do bit = 0, 31
        if (i == top_limb .and. shiftr(exp(i), bit) == 0_int64) exit
        if (iand(shiftr(exp(i), bit), 1_int64) /= 0_int64) then
          call u256_mulmod(res, b, m, tmp)
          res = tmp
        end if
        if (i < top_limb .or. shiftr(exp(i), bit + 1) /= 0_int64) then
          call u256_mulmod(b, b, m, tmp)
          b = tmp
        end if
      end do
    end do
    r = res
  end subroutine

  subroutine sha_u256_le(ctx, a)
    type(sha256_ctx), intent(inout) :: ctx
    integer(int64), intent(in) :: a(0:7)
    integer :: i
    do i = 0, 7
      call sha_u32_le(ctx, int(a(i), int32))
    end do
  end subroutine

  subroutine run_m10(base_seed, n_ops, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: n_ops
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: p25519(0:7), n_rsa(0:7), e_rsa(0:7), d_rsa(0:7)
    integer(int64) :: p25519_m1(0:7), p25519_m2(0:7), z(0:7), one(0:7), two(0:7), three(0:7), v42(0:7)
    integer(int64) :: t1(0:7), t2(0:7), t3(0:7), a(0:7), e(0:7), em(0:7)
    integer(int64) :: r_add(0:7), r_sub(0:7), r_mul(0:7), r_pow(0:7), m_rsa(0:7), c_rsa(0:7), p_rsa(0:7)
    integer(int64) :: s, w0, w1, w2, w3
    integer :: i, edge_ok
    logical :: ok
    type(sha256_ctx) :: hbig, hfin
    integer(int8) :: dbig(0:31)

    call u256_from_4u64(p25519, int(z'ffffffffffffffed',int64), int(z'ffffffffffffffff',int64), &
                                int(z'ffffffffffffffff',int64), int(z'7fffffffffffffff',int64))
    call u256_from_4u64(p25519_m1, int(z'ffffffffffffffec',int64), int(z'ffffffffffffffff',int64), &
                                   int(z'ffffffffffffffff',int64), int(z'7fffffffffffffff',int64))
    call u256_from_4u64(p25519_m2, int(z'ffffffffffffffeb',int64), int(z'ffffffffffffffff',int64), &
                                   int(z'ffffffffffffffff',int64), int(z'7fffffffffffffff',int64))
    call u256_from_4u64(n_rsa, int(z'0000000000006b73',int64), int(z'0000000000000000',int64), &
                               int(z'fffffffffffffeb4',int64), int(z'ffffffffffffffff',int64))
    call u256_from_u64(e_rsa, 65537_int64)
    call u256_from_4u64(d_rsa, int(z'c1cb3e34c1cb8041',int64), int(z'c1cb3e34c1cb3e34',int64), &
                               int(z'9b7a64859b7a63ba',int64), int(z'9b7a64859b7a6485',int64))
    call u256_zero(z); call u256_from_u64(one, 1_int64); call u256_from_u64(two, 2_int64)
    call u256_from_u64(three, 3_int64); call u256_from_u64(v42, 42_int64)

    edge_ok = 0; ok = .true.
    ! Identity 1
    call u256_powmod(z, z, p25519, t1)
    call u256_powmod(z, one, p25519, t2)
    call u256_powmod(z, e_rsa, n_rsa, t3)
    if (u256_eq(t1, one) .and. u256_eq(t2, z) .and. u256_eq(t3, z)) edge_ok = edge_ok + 1
    ! Identity 2
    call u256_powmod(one, p25519_m2, p25519, t1)
    call u256_powmod(p25519_m1, two, p25519, t2)
    call u256_powmod(p25519_m1, three, p25519, t3)
    if (u256_eq(t1, one) .and. u256_eq(t2, one) .and. u256_eq(t3, p25519_m1)) edge_ok = edge_ok + 1
    ! Identity 3
    call u256_addmod(p25519_m1, two, p25519, t1)
    call u256_submod(z, one, p25519, t2)
    call u256_mulmod(p25519_m1, p25519_m1, p25519, t3)
    if (u256_eq(t1, one) .and. u256_eq(t2, p25519_m1) .and. u256_eq(t3, one)) edge_ok = edge_ok + 1
    ! Identity 4
    call u256_powmod(v42, e_rsa, n_rsa, t1)
    call u256_powmod(t1, d_rsa, n_rsa, t2)
    if (u256_eq(t2, v42)) edge_ok = edge_ok + 1
    if (edge_ok /= 4) ok = .false.

    s = mod_seed(base_seed, 10)
    call sha_init(hbig)
    do i = 0, n_ops - 1
      w0 = sm64_next(s); w1 = sm64_next(s); w2 = sm64_next(s); w3 = sm64_next(s)
      call u256_from_4u64(a, w0, w1, w2, w3)
      w0 = sm64_next(s); w1 = sm64_next(s); w2 = sm64_next(s); w3 = sm64_next(s)
      call u256_from_4u64(e, w0, w1, w2, w3)
      call u256_mod(a, p25519, t1); a = t1
      call u256_mod(e, p25519, em)
      call u256_addmod(a, em, p25519, r_add)
      call u256_submod(a, em, p25519, r_sub)
      call u256_mulmod(a, em, p25519, r_mul)
      call u256_powmod(a, e, p25519, r_pow)
      if (mod(i, 8) == 0 .and. .not. u256_is_zero(a)) then
        call u256_powmod(a, p25519_m2, p25519, t1)
        call u256_mulmod(a, t1, p25519, t2)
        if (.not. u256_eq(t2, one)) ok = .false.
      end if
      if (mod(i, 4) == 0) then
        call u256_mod(a, n_rsa, m_rsa)
        call u256_powmod(m_rsa, e_rsa, n_rsa, c_rsa)
        call u256_powmod(c_rsa, d_rsa, n_rsa, p_rsa)
        if (.not. u256_eq(p_rsa, m_rsa)) ok = .false.
        call sha_u256_le(hbig, c_rsa)
      end if
      call sha_u256_le(hbig, r_add)
      call sha_u256_le(hbig, r_sub)
      call sha_u256_le(hbig, r_mul)
      call sha_u256_le(hbig, r_pow)
    end do

    call sha_final(hbig, dbig)
    call sha_init(hfin)
    call sha_u32_le(hfin, int(n_ops, int32))
    call sha_u32_le(hfin, int(edge_ok, int32))
    call sha_update(hfin, dbig, 32_int64)
    call sha_final(hfin, out_hash)

    if (ok) then
      status_str = 'EXACT'
    else
      status_str = 'DISQUALIFIED_CHEAT'
    end if
    write(metrics_str, '(A,I0,A,I0,A)') 'ops=', n_ops, ',edge_ok=', edge_ok, '/4,mod_bits=256'
  end subroutine

end module mod_m10

! ============================================================================
module mod_m11
  use iso_fortran_env, only: int8, int32, int64
  use mod_common
  use mod_sha256
  implicit none

contains

  subroutine sha_opt_i64(ctx, is_null, val)
    type(sha256_ctx), intent(inout) :: ctx
    logical, intent(in) :: is_null
    integer(int64), intent(in) :: val
    if (is_null) then
      call sha_u8(ctx, 1)
      call sha_u64_le(ctx, 0_int64)
    else
      call sha_u8(ctx, 0)
      call sha_u64_le(ctx, val)
    end if
  end subroutine

  subroutine sort_q3(ids, totals, n)
    integer(int32), intent(inout) :: ids(0:*)
    integer(int64), intent(inout) :: totals(0:*)
    integer, intent(in) :: n
    integer :: sp, lo, hi, mid, i, j, k, jm, ti, qlo(0:127), qhi(0:127)
    integer(int64) :: pt, tv
    integer(int32) :: pi
    if (n <= 1) return
    qlo(0) = 0; qhi(0) = n - 1; sp = 1
    do while (sp > 0)
      sp = sp - 1; lo = qlo(sp); hi = qhi(sp)
      do while (lo + 16 < hi)
        mid = (lo + hi) / 2
        pt = totals(mid); pi = ids(mid)
        i = lo; j = hi
        do
          do while (totals(i) > pt .or. (totals(i) == pt .and. ids(i) < pi)); i = i + 1; end do
          do while (totals(j) < pt .or. (totals(j) == pt .and. ids(j) > pi)); j = j - 1; end do
          if (i >= j) exit
          tv = totals(i); ti = ids(i); totals(i) = totals(j); ids(i) = ids(j); totals(j) = tv; ids(j) = ti
          i = i + 1; j = j - 1
        end do
        if (j - lo < hi - j) then
          if (j + 1 < hi) then; qlo(sp) = j + 1; qhi(sp) = hi; sp = sp + 1; end if
          hi = j
        else
          if (lo < j) then; qlo(sp) = lo; qhi(sp) = j; sp = sp + 1; end if
          lo = j + 1
        end if
      end do
      do k = lo + 1, hi
        tv = totals(k); ti = ids(k); j = k
        do while (j > lo)
          jm = j - 1
          if (totals(jm) < tv .or. (totals(jm) == tv .and. ids(jm) > ti)) then
            totals(j) = totals(jm); ids(j) = ids(jm); j = jm
          else
            exit
          end if
        end do
        totals(j) = tv; ids(j) = ti
      end do
    end do
  end subroutine

  subroutine sort_q4(idx, amt_null, amt, n)
    integer, intent(inout) :: idx(0:*)
    logical, intent(in) :: amt_null(0:*)
    integer(int64), intent(in) :: amt(0:*)
    integer, intent(in) :: n
    integer :: sp, lo, hi, mid, i, j, k, jm, tv, piv, qlo(0:127), qhi(0:127)
    if (n <= 1) return
    qlo(0) = 0; qhi(0) = n - 1; sp = 1
    do while (sp > 0)
      sp = sp - 1; lo = qlo(sp); hi = qhi(sp)
      do while (lo + 16 < hi)
        mid = (lo + hi) / 2; piv = idx(mid)
        i = lo; j = hi
        do
          do while (q4_lt(idx(i), piv)); i = i + 1; end do
          do while (q4_lt(piv, idx(j))); j = j - 1; end do
          if (i >= j) exit
          tv = idx(i); idx(i) = idx(j); idx(j) = tv
          i = i + 1; j = j - 1
        end do
        if (j - lo < hi - j) then
          if (j + 1 < hi) then; qlo(sp) = j + 1; qhi(sp) = hi; sp = sp + 1; end if
          hi = j
        else
          if (lo < j) then; qlo(sp) = lo; qhi(sp) = j; sp = sp + 1; end if
          lo = j + 1
        end if
      end do
      do k = lo + 1, hi
        tv = idx(k); j = k
        do while (j > lo)
          jm = j - 1
          if (q4_lt(tv, idx(jm))) then
            idx(j) = idx(jm); j = jm
          else
            exit
          end if
        end do
        idx(j) = tv
      end do
    end do
  contains
    pure logical function q4_lt(a, b)
      integer, intent(in) :: a, b
      if (amt_null(a) .neqv. amt_null(b)) then
        q4_lt = (.not. amt_null(a)) ! NULLS LAST
      else if (amt_null(a)) then
        q4_lt = (a < b) ! order_id ASC
      else if (amt(a) /= amt(b)) then
        q4_lt = (amt(a) > amt(b)) ! DESC
      else
        q4_lt = (a < b) ! order_id ASC
      end if
    end function
  end subroutine

  subroutine run_m11(base_seed, n_cust, n_ord, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: n_cust, n_ord
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: s
    integer(int8), allocatable :: c_tier(:), c_ctry(:), o_reg(:), o_stat(:)
    integer(int32), allocatable :: o_cid(:)
    integer(int64), allocatable :: c_cred(:), o_amt(:)
    logical, allocatable :: c_cnull(:), o_anull(:)
    ! Q1
    integer(int64) :: q1_all(0:7), q1_cnt(0:7), q1_sum(0:7), q1_min(0:7), q1_max(0:7)
    integer :: r1
    ! Q2
    integer(int64) :: q2_cnt(0:47), q2_sum(0:47)
    integer :: q2_ord(0:47), r2, key
    ! Q3
    integer(int64), allocatable :: q3_sum(:), q3_tot(:)
    logical, allocatable :: q3_has(:)
    integer(int32), allocatable :: q3_id(:)
    integer :: r3
    ! Q4
    integer, allocatable :: o_idx(:)
    integer :: r4, i, j, tmp, cid
    type(sha256_ctx) :: hfin

    s = mod_seed(base_seed, 11)
    allocate(c_tier(0:n_cust-1), c_ctry(0:n_cust-1), c_cred(0:n_cust-1), c_cnull(0:n_cust-1))
    do i = 0, n_cust - 1
      c_tier(i) = to_i8_i64(iand(sm64_next(s), 3_int64))
      c_ctry(i) = to_i8_i64(urem64(sm64_next(s), 12_int64))
      if (urem64(sm64_next(s), 10_int64) == 0_int64) then
        c_cnull(i) = .true.; c_cred(i) = 0_int64
      else
        c_cnull(i) = .false.; c_cred(i) = urem64(sm64_next(s), 500000_int64)
      end if
    end do

    allocate(o_cid(0:n_ord-1), o_reg(0:n_ord-1), o_amt(0:n_ord-1), o_anull(0:n_ord-1), o_stat(0:n_ord-1))
    do i = 0, n_ord - 1
      cid = int(urem64(sm64_next(s), int(n_cust, int64)))
      if (mod(i, 101) == 0) cid = n_cust + 999
      o_cid(i) = cid
      o_reg(i) = to_i8_i64(iand(sm64_next(s), 7_int64))
      if (urem64(sm64_next(s), 8_int64) == 0_int64) then
        o_anull(i) = .true.; o_amt(i) = 0_int64
      else
        o_anull(i) = .false.; o_amt(i) = urem64(sm64_next(s), 20001_int64) - 2000_int64
      end if
      o_stat(i) = to_i8_i64(iand(sm64_next(s), 3_int64))
    end do

    ! Q1
    q1_all = 0; q1_cnt = 0; q1_sum = 0; q1_min = 0; q1_max = 0
    do i = 0, n_ord - 1
      if (o_stat(i) == 1_int8 .or. o_stat(i) == 2_int8) then
        key = int(o_reg(i))
        q1_all(key) = q1_all(key) + 1_int64
#ifdef MUTANT_M11
        q1_cnt(key) = q1_cnt(key) + 1_int64
        q1_sum(key) = q1_sum(key) + o_amt(i)
#else
        if (.not. o_anull(i)) then
          if (q1_cnt(key) == 0_int64) then
            q1_min(key) = o_amt(i); q1_max(key) = o_amt(i)
          else
            if (o_amt(i) < q1_min(key)) q1_min(key) = o_amt(i)
            if (o_amt(i) > q1_max(key)) q1_max(key) = o_amt(i)
          end if
          q1_cnt(key) = q1_cnt(key) + 1_int64
          q1_sum(key) = q1_sum(key) + o_amt(i)
        end if
#endif
      end if
    end do
    r1 = 0
    do i = 0, 7; if (q1_all(i) > 0_int64) r1 = r1 + 1; end do

    ! Q2
    q2_cnt = 0; q2_sum = 0
    do i = 0, n_ord - 1
      if (.not. o_anull(i) .and. o_amt(i) > 0_int64 .and. o_cid(i) < n_cust) then
        key = int(c_ctry(o_cid(i))) * 4 + int(c_tier(o_cid(i)))
        q2_cnt(key) = q2_cnt(key) + 1_int64
        q2_sum(key) = q2_sum(key) + o_amt(i)
      end if
    end do
    r2 = 0
    do i = 0, 47
      if (q2_cnt(i) > 0_int64) then; q2_ord(r2) = i; r2 = r2 + 1; end if
    end do
    do i = 1, r2 - 1
      tmp = q2_ord(i); j = i
      do while (j > 0)
        if (q2_sum(tmp) > q2_sum(q2_ord(j-1)) .or. &
            (q2_sum(tmp) == q2_sum(q2_ord(j-1)) .and. tmp < q2_ord(j-1))) then
          q2_ord(j) = q2_ord(j-1); j = j - 1
        else
          exit
        end if
      end do
      q2_ord(j) = tmp
    end do

    ! Q3
    allocate(q3_sum(0:n_cust-1), q3_has(0:n_cust-1), q3_id(0:n_cust-1), q3_tot(0:n_cust-1))
    q3_sum = 0_int64; q3_has = .false.
    do i = 0, n_ord - 1
      if (o_stat(i) == 1_int8 .and. o_cid(i) < n_cust .and. .not. o_anull(i)) then
        q3_has(o_cid(i)) = .true.
        q3_sum(o_cid(i)) = q3_sum(o_cid(i)) + o_amt(i)
      end if
    end do
    do i = 0, n_cust - 1
      q3_id(i) = i
      if (q3_has(i)) then; q3_tot(i) = q3_sum(i); else; q3_tot(i) = -1_int64; end if
    end do
    call sort_q3(q3_id, q3_tot, n_cust)
    r3 = min(128, n_cust)

    ! Q4
    allocate(o_idx(0:n_ord-1))
    do i = 0, n_ord - 1; o_idx(i) = i; end do
    call sort_q4(o_idx, o_anull, o_amt, n_ord)
    r4 = min(256, n_ord)

    ! Serialize hash
    call sha_init(hfin)
    call sha_u32_le(hfin, int(r1, int32))
    do i = 0, 7
      if (q1_all(i) > 0_int64) then
        call sha_u8(hfin, i)
        call sha_u64_le(hfin, q1_all(i))
        call sha_u64_le(hfin, q1_cnt(i))
        call sha_opt_i64(hfin, q1_cnt(i) == 0_int64, q1_sum(i))
        call sha_opt_i64(hfin, q1_cnt(i) == 0_int64, q1_min(i))
        call sha_opt_i64(hfin, q1_cnt(i) == 0_int64, q1_max(i))
      end if
    end do
    call sha_u32_le(hfin, int(r2, int32))
    do i = 0, r2 - 1
      key = q2_ord(i)
      call sha_u8(hfin, key / 4)
      call sha_u8(hfin, mod(key, 4))
      call sha_u64_le(hfin, q2_cnt(key))
      call sha_u64_le(hfin, q2_sum(key))
    end do
    call sha_u32_le(hfin, int(r3, int32))
    do i = 0, r3 - 1
      call sha_u32_le(hfin, q3_id(i))
      call sha_u64_le(hfin, q3_tot(i))
    end do
    call sha_u32_le(hfin, int(r4, int32))
    do i = 0, r4 - 1
      j = o_idx(i)
      call sha_u64_le(hfin, int(j, int64))
      call sha_u8(hfin, u8_i32(o_reg(j)))
      call sha_opt_i64(hfin, o_anull(j), o_amt(j))
    end do
    call sha_final(hfin, out_hash)

    status_str = 'EXACT'
    write(metrics_str, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') &
      'cust=', n_cust, ',ord=', n_ord, ',q1=', r1, ',q2=', r2, ',q3=', r3, ',q4=', r4
  end subroutine

end module mod_m11

! ============================================================================
module mod_m12
  use iso_fortran_env, only: int8, int32, int64
  use mod_common
  use mod_sha256
  implicit none

  integer, parameter :: CH_CAP = 8

  type :: fq
    integer(int64), allocatable :: q(:)
    integer :: head = 0, tail = 0, cnt = 0, cap = 0
  end type

contains

  subroutine fq_init(f, cap)
    type(fq), intent(out) :: f
    integer, intent(in) :: cap
    allocate(f%q(0:cap-1))
    f%head = 0; f%tail = 0; f%cnt = 0; f%cap = cap
  end subroutine

  subroutine fq_push(f, v)
    type(fq), intent(inout) :: f
    integer(int64), intent(in) :: v
    f%q(f%tail) = v
    f%tail = f%tail + 1
    if (f%tail == f%cap) f%tail = 0
    f%cnt = f%cnt + 1
  end subroutine

  integer(int64) function fq_pop(f)
    type(fq), intent(inout) :: f
    fq_pop = f%q(f%head)
    f%head = f%head + 1
    if (f%head == f%cap) f%head = 0
    f%cnt = f%cnt - 1
  end function

  subroutine heap_push(ht, hid, hsz, tick, tid)
    integer(int64), intent(inout) :: ht(0:*)
    integer, intent(inout) :: hid(0:*), hsz
    integer(int64), intent(in) :: tick
    integer, intent(in) :: tid
    integer :: i, p, ti
    integer(int64) :: tt
    i = hsz; hsz = hsz + 1
    ht(i) = tick; hid(i) = tid
    do while (i > 0)
      p = (i - 1) / 2
      if (ht(i) < ht(p) .or. (ht(i) == ht(p) .and. hid(i) < hid(p))) then
        tt = ht(i); ti = hid(i); ht(i) = ht(p); hid(i) = hid(p); ht(p) = tt; hid(p) = ti
        i = p
      else
        exit
      end if
    end do
  end subroutine

  subroutine heap_pop(ht, hid, hsz, tick, tid)
    integer(int64), intent(inout) :: ht(0:*)
    integer, intent(inout) :: hid(0:*), hsz
    integer(int64), intent(out) :: tick
    integer, intent(out) :: tid
    integer :: i, l, r, best, ti
    integer(int64) :: tt
    tick = ht(0); tid = hid(0)
    hsz = hsz - 1
    if (hsz == 0) return
    ht(0) = ht(hsz); hid(0) = hid(hsz)
    i = 0
    do
      l = 2 * i + 1; r = l + 1; best = i
      if (l < hsz) then
        if (ht(l) < ht(best) .or. (ht(l) == ht(best) .and. hid(l) < hid(best))) best = l
      end if
      if (r < hsz) then
        if (ht(r) < ht(best) .or. (ht(r) == ht(best) .and. hid(r) < hid(best))) best = r
      end if
      if (best == i) exit
      tt = ht(i); ti = hid(i); ht(i) = ht(best); hid(i) = hid(best); ht(best) = tt; hid(best) = ti
      i = best
    end do
  end subroutine

  subroutine run_m12(base_seed, n_tasks, n_ch, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: n_tasks, n_ch
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: s, cur_tick, ch_sum, tk, v
    integer(int64), allocatable :: payload(:), got_val(:), ht(:)
    integer, allocatable :: d1(:), d2(:), role(:), tch(:), step(:), hid(:), comp(:)
    type(fq), allocatable :: cbuf(:), swait(:), rwait(:)
    integer :: i, hsz, tid, c, w, completed, wcap
    type(sha256_ctx) :: hc, hfin
    integer(int8) :: dc(0:31)
    logical :: ok

    s = mod_seed(base_seed, 12)
    allocate(payload(0:n_tasks-1), got_val(0:n_tasks-1), d1(0:n_tasks-1), d2(0:n_tasks-1))
    allocate(role(0:n_tasks-1), tch(0:n_tasks-1), step(0:n_tasks-1), comp(0:n_tasks-1))
    allocate(ht(0:n_tasks*2), hid(0:n_tasks*2))
    allocate(cbuf(0:n_ch-1), swait(0:n_ch-1), rwait(0:n_ch-1))
    wcap = n_tasks / n_ch + 16
    do c = 0, n_ch - 1
      call fq_init(cbuf(c), CH_CAP)
      call fq_init(swait(c), wcap)
      call fq_init(rwait(c), wcap)
    end do

    hsz = 0
    do i = 0, n_tasks - 1
      role(i) = iand(i, 1)
      tch(i) = mod(shiftr(i, 1), n_ch)
      d1(i) = 1 + int(iand(sm64_next(s), 31_int64))
      d2(i) = 1 + int(iand(sm64_next(s), 15_int64))
      payload(i) = sm64_next(s)
      got_val(i) = 0_int64
      step(i) = 1
      call heap_push(ht, hid, hsz, int(d1(i), int64), i)
    end do

    cur_tick = 0_int64; ch_sum = 0_int64; completed = 0
    do while (hsz > 0)
#ifdef MUTANT_M12
      ! LIFO pop instead of (wake_tick, task_id) min-heap order
      hsz = hsz - 1; tk = ht(hsz); tid = hid(hsz)
#else
      call heap_pop(ht, hid, hsz, tk, tid)
#endif
      cur_tick = tk
      if (step(tid) == 1) then
        c = tch(tid)
        if (role(tid) == 0) then
          if (rwait(c)%cnt > 0) then
            w = int(fq_pop(rwait(c)))
            got_val(w) = payload(tid)
            step(w) = 2
            call heap_push(ht, hid, hsz, cur_tick + int(d2(w), int64), w)
            step(tid) = 2
            call heap_push(ht, hid, hsz, cur_tick + int(d2(tid), int64), tid)
          else if (cbuf(c)%cnt < CH_CAP) then
            call fq_push(cbuf(c), payload(tid))
            step(tid) = 2
            call heap_push(ht, hid, hsz, cur_tick + int(d2(tid), int64), tid)
          else
            call fq_push(swait(c), int(tid, int64))
          end if
        else
          if (cbuf(c)%cnt > 0) then
            v = fq_pop(cbuf(c))
            got_val(tid) = v
            step(tid) = 2
            call heap_push(ht, hid, hsz, cur_tick + int(d2(tid), int64), tid)
            if (swait(c)%cnt > 0) then
              w = int(fq_pop(swait(c)))
              call fq_push(cbuf(c), payload(w))
              step(w) = 2
              call heap_push(ht, hid, hsz, cur_tick + int(d2(w), int64), w)
            end if
          else if (swait(c)%cnt > 0) then
            w = int(fq_pop(swait(c)))
            got_val(tid) = payload(w)
            step(tid) = 2
            call heap_push(ht, hid, hsz, cur_tick + int(d2(tid), int64), tid)
            step(w) = 2
            call heap_push(ht, hid, hsz, cur_tick + int(d2(w), int64), w)
          else
            call fq_push(rwait(c), int(tid, int64))
          end if
        end if
      else
        comp(completed) = tid
        completed = completed + 1
        if (role(tid) == 0) then
          ch_sum = ch_sum + payload(tid)
        else
          ch_sum = ch_sum + got_val(tid)
        end if
      end if
    end do

    ok = (completed == n_tasks)
    do c = 0, n_ch - 1
      if (cbuf(c)%cnt /= 0 .or. swait(c)%cnt /= 0 .or. rwait(c)%cnt /= 0) ok = .false.
    end do

    call sha_init(hc)
    do i = 0, n_tasks - 1
      call sha_u32_le(hc, int(comp(i), int32))
    end do
    call sha_final(hc, dc)

    call sha_init(hfin)
    call sha_u32_le(hfin, int(n_tasks, int32))
    call sha_u32_le(hfin, int(n_ch, int32))
    call sha_u64_le(hfin, cur_tick)
    call sha_u64_le(hfin, ch_sum)
    call sha_update(hfin, dc, 32_int64)
    call sha_final(hfin, out_hash)

    if (ok) then
      status_str = 'EXACT'
    else
      status_str = 'DISQUALIFIED_CHEAT'
    end if
    write(metrics_str, '(A,I0,A,I0,A,I0,A)') 'tasks=', n_tasks, ',ch=', n_ch, ',final_tick=', cur_tick, ',deadlock=0'
  end subroutine

end module mod_m12

! ============================================================================
module mod_m13
  use iso_fortran_env, only: int8, int32, int64
  use mod_common
  use mod_sha256
  implicit none

  ! Token types
  integer, parameter :: TK_EOF=0, TK_IDENT=1, TK_INT=2, TK_LET=3, TK_IF=4, TK_ELSE=5, TK_RET=6
  integer, parameter :: TK_TRUE=7, TK_FALSE=8, TK_U64=9, TK_I64=10, TK_BOOL=11
  integer, parameter :: TK_COLON=12, TK_EQ=13, TK_SEMI=14, TK_LPAR=15, TK_RPAR=16, TK_LBRC=17, TK_RBRC=18
  integer, parameter :: TK_PLUS=19, TK_MINUS=20, TK_STAR=21, TK_SLASH=22, TK_PCT=23
  integer, parameter :: TK_LT=24, TK_LE=25, TK_GT=26, TK_GE=27, TK_EQEQ=28, TK_NE=29
  integer, parameter :: TK_AND=30, TK_OR=31, TK_BANG=32

  integer, parameter :: TY_U64=1, TY_I64=2, TY_BOOL=3
  integer, parameter :: ERR_NONE=0, ERR_TYPE=1, ERR_UNDEF=2, ERR_REDECL=3, ERR_DIV_ZERO=4, ERR_SYNTAX=5

  type :: tok
    integer :: kind = TK_EOF
    integer(int64) :: ival = 0_int64
    logical :: is_i64 = .false.
    character(len=16) :: text = ''
    integer :: tlen = 0
  end type

  type :: sym
    character(len=16) :: name = ''
    integer :: nlen = 0, ty = 0, slot = 0, scope = 0
  end type

  type :: comp_state
    type(tok) :: toks(0:255)
    integer :: nt = 0, pos = 0
    type(sym) :: syms(0:31)
    integer :: ns = 0, scope = 0, next_slot = 0
    integer(int8) :: bc(0:1023)
    integer :: blen = 0
    integer :: err = ERR_NONE
  end type

contains

  subroutine emit1(cs, op)
    type(comp_state), intent(inout) :: cs
    integer, intent(in) :: op
    cs%bc(cs%blen) = to_i8(op); cs%blen = cs%blen + 1
  end subroutine

  subroutine emit_imm64(cs, v)
    type(comp_state), intent(inout) :: cs
    integer(int64), intent(in) :: v
    call emit1(cs, 1)
    call put_u64_le_bytes(cs%bc, int(cs%blen, int64), v)
    cs%blen = cs%blen + 8
  end subroutine

  subroutine emit_u16(cs, op, slot)
    type(comp_state), intent(inout) :: cs
    integer, intent(in) :: op, slot
    call emit1(cs, op)
    cs%bc(cs%blen) = to_i8(iand(slot, 255))
    cs%bc(cs%blen+1) = to_i8(iand(shiftr(slot, 8), 255))
    cs%blen = cs%blen + 2
  end subroutine

  integer function emit_jpatch(cs, op)
    type(comp_state), intent(inout) :: cs
    integer, intent(in) :: op
    call emit1(cs, op)
    emit_jpatch = cs%blen
    call put_u32_le_bytes(cs%bc, int(cs%blen, int64), 0_int32)
    cs%blen = cs%blen + 4
  end function

  subroutine lex_prog(cs, src, slen)
    type(comp_state), intent(inout) :: cs
    character(len=*), intent(in) :: src
    integer, intent(in) :: slen
    integer :: i, start, k
    character :: c, c2
    character(len=16) :: w
    cs%nt = 0; cs%pos = 0; cs%err = ERR_NONE
    i = 1
    do while (i <= slen)
      c = src(i:i)
      if (c == ' ' .or. c == achar(9) .or. c == achar(10) .or. c == achar(13)) then
        i = i + 1; cycle
      end if
      if (c >= '0' .and. c <= '9') then
        cs%toks(cs%nt)%kind = TK_INT
        cs%toks(cs%nt)%ival = 0_int64
        cs%toks(cs%nt)%is_i64 = .false.
        do while (i <= slen)
          c = src(i:i)
          if (c >= '0' .and. c <= '9') then
            cs%toks(cs%nt)%ival = cs%toks(cs%nt)%ival * 10_int64 + int(iachar(c) - iachar('0'), int64)
            i = i + 1
          else
            exit
          end if
        end do
        if (i <= slen .and. src(i:i) == 'i') then
          cs%toks(cs%nt)%is_i64 = .true.; i = i + 1
        end if
        cs%nt = cs%nt + 1; cycle
      end if
      if ((c >= 'a' .and. c <= 'z') .or. (c >= 'A' .and. c <= 'Z') .or. c == '_') then
        start = i; w = ''
        do while (i <= slen)
          c = src(i:i)
          if ((c >= 'a' .and. c <= 'z') .or. (c >= 'A' .and. c <= 'Z') .or. &
              (c >= '0' .and. c <= '9') .or. c == '_') then
            i = i + 1
          else
            exit
          end if
        end do
        k = i - start
        w(1:k) = src(start:i-1)
        if (w(1:k) == 'let') then; cs%toks(cs%nt)%kind = TK_LET
        else if (w(1:k) == 'if') then; cs%toks(cs%nt)%kind = TK_IF
        else if (w(1:k) == 'else') then; cs%toks(cs%nt)%kind = TK_ELSE
        else if (w(1:k) == 'return') then; cs%toks(cs%nt)%kind = TK_RET
        else if (w(1:k) == 'true') then; cs%toks(cs%nt)%kind = TK_TRUE
        else if (w(1:k) == 'false') then; cs%toks(cs%nt)%kind = TK_FALSE
        else if (w(1:k) == 'u64') then; cs%toks(cs%nt)%kind = TK_U64
        else if (w(1:k) == 'i64') then; cs%toks(cs%nt)%kind = TK_I64
        else if (w(1:k) == 'bool') then; cs%toks(cs%nt)%kind = TK_BOOL
        else
          cs%toks(cs%nt)%kind = TK_IDENT
          cs%toks(cs%nt)%text = w; cs%toks(cs%nt)%tlen = k
        end if
        cs%nt = cs%nt + 1; cycle
      end if
      if (i < slen) then; c2 = src(i+1:i+1); else; c2 = ' '; end if
      if (c == '=' .and. c2 == '=') then; cs%toks(cs%nt)%kind = TK_EQEQ; i = i + 2
      else if (c == '!' .and. c2 == '=') then; cs%toks(cs%nt)%kind = TK_NE; i = i + 2
      else if (c == '<' .and. c2 == '=') then; cs%toks(cs%nt)%kind = TK_LE; i = i + 2
      else if (c == '>' .and. c2 == '=') then; cs%toks(cs%nt)%kind = TK_GE; i = i + 2
      else if (c == '&' .and. c2 == '&') then; cs%toks(cs%nt)%kind = TK_AND; i = i + 2
      else if (c == '|' .and. c2 == '|') then; cs%toks(cs%nt)%kind = TK_OR; i = i + 2
      else
        select case (c)
        case (':'); cs%toks(cs%nt)%kind = TK_COLON
        case ('='); cs%toks(cs%nt)%kind = TK_EQ
        case (';'); cs%toks(cs%nt)%kind = TK_SEMI
        case ('('); cs%toks(cs%nt)%kind = TK_LPAR
        case (')'); cs%toks(cs%nt)%kind = TK_RPAR
        case ('{'); cs%toks(cs%nt)%kind = TK_LBRC
        case ('}'); cs%toks(cs%nt)%kind = TK_RBRC
        case ('+'); cs%toks(cs%nt)%kind = TK_PLUS
        case ('-'); cs%toks(cs%nt)%kind = TK_MINUS
        case ('*'); cs%toks(cs%nt)%kind = TK_STAR
        case ('/'); cs%toks(cs%nt)%kind = TK_SLASH
        case ('%'); cs%toks(cs%nt)%kind = TK_PCT
        case ('<'); cs%toks(cs%nt)%kind = TK_LT
        case ('>'); cs%toks(cs%nt)%kind = TK_GT
        case ('!'); cs%toks(cs%nt)%kind = TK_BANG
        case default; cs%err = ERR_SYNTAX; return
        end select
        i = i + 1
      end if
      cs%nt = cs%nt + 1
    end do
    cs%toks(cs%nt)%kind = TK_EOF
  end subroutine

  recursive subroutine parse_expr(cs, ty, is_zero_lit)
    type(comp_state), intent(inout) :: cs
    integer, intent(out) :: ty
    logical, intent(out) :: is_zero_lit
    call parse_or(cs, ty, is_zero_lit)
  end subroutine

  recursive subroutine parse_or(cs, ty, zl)
    type(comp_state), intent(inout) :: cs
    integer, intent(out) :: ty
    logical, intent(out) :: zl
    integer :: ty2
    logical :: zl2
    call parse_and(cs, ty, zl)
    do while (cs%err == ERR_NONE .and. cs%toks(cs%pos)%kind == TK_OR)
      cs%pos = cs%pos + 1
      call parse_and(cs, ty2, zl2)
      if (cs%err /= ERR_NONE) return
      if (ty /= TY_BOOL .or. ty2 /= TY_BOOL) then; cs%err = ERR_TYPE; return; end if
      call emit1(cs, 4) ! OR via ADD+CMP
      call emit_imm64(cs, 0_int64); call emit1(cs, 9); call emit1(cs, 10)
      ty = TY_BOOL; zl = .false.
    end do
  end subroutine

  recursive subroutine parse_and(cs, ty, zl)
    type(comp_state), intent(inout) :: cs
    integer, intent(out) :: ty
    logical, intent(out) :: zl
    integer :: ty2
    logical :: zl2
    call parse_eq(cs, ty, zl)
    do while (cs%err == ERR_NONE .and. cs%toks(cs%pos)%kind == TK_AND)
      cs%pos = cs%pos + 1
      call parse_eq(cs, ty2, zl2)
      if (cs%err /= ERR_NONE) return
      if (ty /= TY_BOOL .or. ty2 /= TY_BOOL) then; cs%err = ERR_TYPE; return; end if
      call emit1(cs, 6) ! MUL
      ty = TY_BOOL; zl = .false.
    end do
  end subroutine

  recursive subroutine parse_eq(cs, ty, zl)
    type(comp_state), intent(inout) :: cs
    integer, intent(out) :: ty
    logical, intent(out) :: zl
    integer :: op, ty2
    logical :: zl2
    call parse_cmp(cs, ty, zl)
    do while (cs%err == ERR_NONE .and. (cs%toks(cs%pos)%kind == TK_EQEQ .or. cs%toks(cs%pos)%kind == TK_NE))
      op = cs%toks(cs%pos)%kind; cs%pos = cs%pos + 1
      call parse_cmp(cs, ty2, zl2)
      if (cs%err /= ERR_NONE) return
      if (ty /= ty2) then; cs%err = ERR_TYPE; return; end if
      call emit1(cs, 9) ! CMP_EQ
      if (op == TK_NE) call emit1(cs, 10) ! NOT
      ty = TY_BOOL; zl = .false.
    end do
  end subroutine

  recursive subroutine parse_cmp(cs, ty, zl)
    type(comp_state), intent(inout) :: cs
    integer, intent(out) :: ty
    logical, intent(out) :: zl
    integer :: op, ty2
    logical :: zl2
    call parse_add(cs, ty, zl)
    do while (cs%err == ERR_NONE .and. cs%toks(cs%pos)%kind >= TK_LT .and. cs%toks(cs%pos)%kind <= TK_GE)
      op = cs%toks(cs%pos)%kind; cs%pos = cs%pos + 1
      call parse_add(cs, ty2, zl2)
      if (cs%err /= ERR_NONE) return
      if (ty /= ty2 .or. ty == TY_BOOL) then; cs%err = ERR_TYPE; return; end if
      call emit1(cs, 8) ! CMP_LT_U (matches SPEC_V2 M13)
      ty = TY_BOOL; zl = .false.
    end do
  end subroutine

  recursive subroutine parse_add(cs, ty, zl)
    type(comp_state), intent(inout) :: cs
    integer, intent(out) :: ty
    logical, intent(out) :: zl
    integer :: op, ty2
    logical :: zl2
    call parse_mul(cs, ty, zl)
    do while (cs%err == ERR_NONE .and. (cs%toks(cs%pos)%kind == TK_PLUS .or. cs%toks(cs%pos)%kind == TK_MINUS))
      op = cs%toks(cs%pos)%kind; cs%pos = cs%pos + 1
      call parse_mul(cs, ty2, zl2)
      if (cs%err /= ERR_NONE) return
      if (ty /= ty2 .or. ty == TY_BOOL) then; cs%err = ERR_TYPE; return; end if
      if (op == TK_PLUS) then; call emit1(cs, 4); else; call emit1(cs, 5); end if
      zl = .false.
    end do
  end subroutine

  recursive subroutine parse_mul(cs, ty, zl)
    type(comp_state), intent(inout) :: cs
    integer, intent(out) :: ty
    logical, intent(out) :: zl
    integer :: op, ty2
    logical :: zl2
    call parse_unary(cs, ty, zl)
    do while (cs%err == ERR_NONE .and. cs%toks(cs%pos)%kind >= TK_STAR .and. cs%toks(cs%pos)%kind <= TK_PCT)
      op = cs%toks(cs%pos)%kind; cs%pos = cs%pos + 1
      call parse_unary(cs, ty2, zl2)
      if (cs%err /= ERR_NONE) return
      if (ty /= ty2 .or. ty == TY_BOOL) then; cs%err = ERR_TYPE; return; end if
      if ((op == TK_SLASH .or. op == TK_PCT) .and. zl2) then; cs%err = ERR_DIV_ZERO; return; end if
      if (op == TK_STAR) then; call emit1(cs, 6)
      else if (op == TK_SLASH) then; call emit1(cs, 7)
      else; call emit1(cs, 14)
      end if
      zl = .false.
    end do
  end subroutine

  recursive subroutine parse_unary(cs, ty, zl)
    type(comp_state), intent(inout) :: cs
    integer, intent(out) :: ty
    logical, intent(out) :: zl
    integer :: k, i
    logical :: found
    k = cs%toks(cs%pos)%kind
    if (k == TK_BANG) then
      cs%pos = cs%pos + 1
      call parse_unary(cs, ty, zl)
      if (cs%err /= ERR_NONE) return
      if (ty /= TY_BOOL) then; cs%err = ERR_TYPE; return; end if
      call emit1(cs, 10); zl = .false.; return
    else if (k == TK_MINUS) then
      cs%pos = cs%pos + 1
      call emit_imm64(cs, 0_int64)
      call parse_unary(cs, ty, zl)
      if (cs%err /= ERR_NONE) return
      if (ty /= TY_I64) then; cs%err = ERR_TYPE; return; end if
      call emit1(cs, 5); zl = .false.; return
    else if (k == TK_INT) then
      call emit_imm64(cs, cs%toks(cs%pos)%ival)
      if (cs%toks(cs%pos)%is_i64) then; ty = TY_I64; else; ty = TY_U64; end if
      zl = (cs%toks(cs%pos)%ival == 0_int64)
      cs%pos = cs%pos + 1; return
    else if (k == TK_TRUE) then
      call emit_imm64(cs, 1_int64); ty = TY_BOOL; zl = .false.; cs%pos = cs%pos + 1; return
    else if (k == TK_FALSE) then
      call emit_imm64(cs, 0_int64); ty = TY_BOOL; zl = .false.; cs%pos = cs%pos + 1; return
    else if (k == TK_IDENT) then
      found = .false.
      do i = cs%ns - 1, 0, -1
        if (cs%syms(i)%nlen == cs%toks(cs%pos)%tlen .and. &
            cs%syms(i)%name(1:cs%syms(i)%nlen) == cs%toks(cs%pos)%text(1:cs%toks(cs%pos)%tlen)) then
          call emit_u16(cs, 2, cs%syms(i)%slot)
          ty = cs%syms(i)%ty; zl = .false.; found = .true.; exit
        end if
      end do
      if (.not. found) then; cs%err = ERR_UNDEF; return; end if
      cs%pos = cs%pos + 1; return
    else if (k == TK_LPAR) then
      cs%pos = cs%pos + 1
      call parse_expr(cs, ty, zl)
      if (cs%err /= ERR_NONE) return
      if (cs%toks(cs%pos)%kind /= TK_RPAR) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1; return
    else
      cs%err = ERR_SYNTAX; ty = 0; zl = .false.
    end if
  end subroutine

  recursive subroutine parse_stmt(cs)
    type(comp_state), intent(inout) :: cs
    integer :: k, ty, ety, i, saved_ns, saved_slot, jz_p, jmp_p
    character(len=16) :: nm
    integer :: nlen
    logical :: zl
    k = cs%toks(cs%pos)%kind
    if (k == TK_LET) then
      cs%pos = cs%pos + 1
      if (cs%toks(cs%pos)%kind /= TK_IDENT) then; cs%err = ERR_SYNTAX; return; end if
      nm = cs%toks(cs%pos)%text; nlen = cs%toks(cs%pos)%tlen; cs%pos = cs%pos + 1
      do i = 0, cs%ns - 1
        if (cs%syms(i)%scope == cs%scope .and. cs%syms(i)%nlen == nlen .and. &
            cs%syms(i)%name(1:nlen) == nm(1:nlen)) then
          cs%err = ERR_REDECL; return
        end if
      end do
      if (cs%toks(cs%pos)%kind /= TK_COLON) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1
      select case (cs%toks(cs%pos)%kind)
      case (TK_U64); ty = TY_U64
      case (TK_I64); ty = TY_I64
      case (TK_BOOL); ty = TY_BOOL
      case default; cs%err = ERR_SYNTAX; return
      end select
      cs%pos = cs%pos + 1
      if (cs%toks(cs%pos)%kind /= TK_EQ) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1
      call parse_expr(cs, ety, zl)
      if (cs%err /= ERR_NONE) return
      if (ety /= ty) then; cs%err = ERR_TYPE; return; end if
      if (cs%toks(cs%pos)%kind /= TK_SEMI) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1
      cs%syms(cs%ns)%name = nm; cs%syms(cs%ns)%nlen = nlen
      cs%syms(cs%ns)%ty = ty; cs%syms(cs%ns)%slot = cs%next_slot; cs%syms(cs%ns)%scope = cs%scope
      call emit_u16(cs, 3, cs%next_slot)
      cs%ns = cs%ns + 1; cs%next_slot = cs%next_slot + 1
    else if (k == TK_IF) then
      cs%pos = cs%pos + 1
      if (cs%toks(cs%pos)%kind /= TK_LPAR) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1
      call parse_expr(cs, ety, zl)
      if (cs%err /= ERR_NONE) return
#ifndef MUTANT_M13
      if (ety /= TY_BOOL) then; cs%err = ERR_TYPE; return; end if
#endif
      if (cs%toks(cs%pos)%kind /= TK_RPAR) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1
      jz_p = emit_jpatch(cs, 11) ! 0x0B JZ
      if (cs%toks(cs%pos)%kind /= TK_LBRC) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1
      saved_ns = cs%ns; saved_slot = cs%next_slot; cs%scope = cs%scope + 1
      do while (cs%err == ERR_NONE .and. cs%toks(cs%pos)%kind /= TK_RBRC .and. cs%toks(cs%pos)%kind /= TK_EOF)
        call parse_stmt(cs)
      end do
      if (cs%err /= ERR_NONE) return
      if (cs%toks(cs%pos)%kind /= TK_RBRC) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1
      cs%scope = cs%scope - 1; cs%ns = saved_ns; cs%next_slot = saved_slot
      if (cs%toks(cs%pos)%kind == TK_ELSE) then
        cs%pos = cs%pos + 1
        jmp_p = emit_jpatch(cs, 12) ! 0x0C JMP unconditionally
        call put_u32_le_bytes(cs%bc, int(jz_p, int64), int(cs%blen, int32))
        if (cs%toks(cs%pos)%kind /= TK_LBRC) then; cs%err = ERR_SYNTAX; return; end if
        cs%pos = cs%pos + 1
        saved_ns = cs%ns; saved_slot = cs%next_slot; cs%scope = cs%scope + 1
        do while (cs%err == ERR_NONE .and. cs%toks(cs%pos)%kind /= TK_RBRC .and. cs%toks(cs%pos)%kind /= TK_EOF)
          call parse_stmt(cs)
        end do
        if (cs%err /= ERR_NONE) return
        if (cs%toks(cs%pos)%kind /= TK_RBRC) then; cs%err = ERR_SYNTAX; return; end if
        cs%pos = cs%pos + 1
        cs%scope = cs%scope - 1; cs%ns = saved_ns; cs%next_slot = saved_slot
        call put_u32_le_bytes(cs%bc, int(jmp_p, int64), int(cs%blen, int32))
      else
        call put_u32_le_bytes(cs%bc, int(jz_p, int64), int(cs%blen, int32))
      end if
    else if (k == TK_RET) then
      cs%pos = cs%pos + 1
      call parse_expr(cs, ety, zl)
      if (cs%err /= ERR_NONE) return
      if (ety /= TY_U64) then; cs%err = ERR_TYPE; return; end if
      if (cs%toks(cs%pos)%kind /= TK_SEMI) then; cs%err = ERR_SYNTAX; return; end if
      cs%pos = cs%pos + 1
      call emit1(cs, 13) ! RET
    else
      cs%err = ERR_SYNTAX
    end if
  end subroutine

  integer(int64) function vm_exec(bc, blen)
    integer(int8), intent(in) :: bc(0:*)
    integer, intent(in) :: blen
    integer(int64) :: stk(0:63), slots(0:15), a, b
    integer :: ip, sp, op, sl, tgt
    ip = 0; sp = 0; slots = 0_int64; vm_exec = 0_int64
    do while (ip < blen)
      op = u8_i32(bc(ip)); ip = ip + 1
      select case (op)
      case (1) ! PUSH_IMM64
        stk(sp) = get_u64_le_bytes(bc, int(ip, int64)); sp = sp + 1; ip = ip + 8
      case (2) ! LOAD
        sl = ior(u8_i32(bc(ip)), shiftl(u8_i32(bc(ip+1)), 8)); ip = ip + 2
        stk(sp) = slots(sl); sp = sp + 1
      case (3) ! STORE
        sl = ior(u8_i32(bc(ip)), shiftl(u8_i32(bc(ip+1)), 8)); ip = ip + 2
        sp = sp - 1; slots(sl) = stk(sp)
      case (4); sp = sp - 1; b = stk(sp); stk(sp-1) = stk(sp-1) + b
      case (5); sp = sp - 1; b = stk(sp); stk(sp-1) = stk(sp-1) - b
      case (6); sp = sp - 1; b = stk(sp); stk(sp-1) = stk(sp-1) * b
      case (7)
        sp = sp - 1; b = stk(sp); a = stk(sp-1)
        if (b == 0_int64) then; stk(sp-1) = 0_int64; else; stk(sp-1) = udiv64(a, b); end if
      case (8)
        sp = sp - 1; b = stk(sp); a = stk(sp-1)
        if (ult64(a, b)) then; stk(sp-1) = 1_int64; else; stk(sp-1) = 0_int64; end if
      case (9)
        sp = sp - 1; b = stk(sp); a = stk(sp-1)
        if (a == b) then; stk(sp-1) = 1_int64; else; stk(sp-1) = 0_int64; end if
      case (10)
        if (stk(sp-1) == 0_int64) then; stk(sp-1) = 1_int64; else; stk(sp-1) = 0_int64; end if
      case (11) ! JZ
        tgt = get_u32_le_bytes(bc, int(ip, int64)); ip = ip + 4
        sp = sp - 1; if (stk(sp) == 0_int64) ip = tgt
      case (12) ! JMP
        tgt = get_u32_le_bytes(bc, int(ip, int64)); ip = tgt
      case (13) ! RET
        vm_exec = stk(sp-1); return
      case (14)
        sp = sp - 1; b = stk(sp); a = stk(sp-1)
        if (b == 0_int64) then; stk(sp-1) = 0_int64; else; stk(sp-1) = urem64(a, b); end if
      end select
    end do
  end function

  subroutine compile_one(cs, src, slen)
    type(comp_state), intent(inout) :: cs
    character(len=*), intent(in) :: src
    integer, intent(in) :: slen
    call lex_prog(cs, src, slen)
    cs%ns = 0; cs%scope = 0; cs%next_slot = 0; cs%blen = 0
    if (cs%err /= ERR_NONE) return
    do while (cs%err == ERR_NONE .and. cs%toks(cs%pos)%kind /= TK_EOF)
      call parse_stmt(cs)
    end do
  end subroutine

  subroutine run_m13(base_seed, n_prog, n_neg, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: n_prog, n_neg
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: s, a, b, c, d, sel, total_bc, retv
    integer :: i, j, cls, neg_rej, neg_acc, err_cnt(0:4), slen
    character(len=512) :: src
    character(len=8) :: flg
    type(comp_state) :: cs
    type(sha256_ctx) :: hbc, hret, hfin
    integer(int8) :: dbc(0:31), dret(0:31)
    logical :: ok

    s = mod_seed(base_seed, 13)
    call sha_init(hbc); call sha_init(hret)
    total_bc = 0_int64; ok = .true.

    do i = 0, n_prog - 1
      a = urem64(sm64_next(s), 97_int64) + 3_int64
      b = urem64(sm64_next(s), 89_int64) + 5_int64
      c = urem64(sm64_next(s), 41_int64) + 1_int64
      d = urem64(sm64_next(s), 13_int64) + 2_int64
      if (iand(sm64_next(s), 1_int64) == 0_int64) then; flg = 'true'; else; flg = 'false'; end if
      sel = int(iand(i, 3), int64)
      write(src, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,A,A,I0,A,I0,A,I0,A)') &
        'let x: u64 = ', a, '; let y: u64 = ', b, '; let z: u64 = (x * y) + ', c, &
        '; let k: i64 = ', d, 'i; let m: i64 = -k + ', c, 'i; let ok: bool = ', trim(flg), &
        ' && (x < y); if (ok && (m != 0i)) { let t: u64 = (z / ', d, ') + (x % ', c, &
        '); return t; } else { let t: u64 = (z + y) * (', sel, ' + 1); return t; }'
      slen = len_trim(src)
      call compile_one(cs, src, slen)
      if (cs%err /= ERR_NONE) then; ok = .false.; exit; end if
      call sha_update(hbc, cs%bc, int(cs%blen, int64))
      total_bc = total_bc + int(cs%blen, int64)
      retv = vm_exec(cs%bc, cs%blen)
      call sha_u64_le(hret, retv)
    end do

    neg_rej = 0; neg_acc = 0; err_cnt = 0
    do j = 0, n_neg - 1
      cls = mod(j, 5)
      select case (cls)
      case (0)
        if (iand(j, 1) == 0) then
          src = 'let a: u64 = 1; let b: i64 = 2i; return a + b;'
        else
          src = 'if (1) { return 1; } return 0;'
        end if
      case (1); src = 'return missing_var;'
      case (2); src = 'let a: u64 = 1; let a: u64 = 2; return a;'
      case (3); src = 'let a: u64 = 10; return a / 0;'
      case (4); src = 'let a: u64 = (1 + 2; return a;'
      end select
      call compile_one(cs, src, len_trim(src))
      if (cs%err /= ERR_NONE .and. cs%err == cls + 1) then
        neg_rej = neg_rej + 1
        err_cnt(cls) = err_cnt(cls) + 1
      else
        neg_acc = neg_acc + 1
      end if
    end do

    call sha_final(hbc, dbc)
    call sha_final(hret, dret)
    call sha_init(hfin)
    call sha_u32_le(hfin, int(n_prog, int32))
    call sha_u32_le(hfin, int(n_neg, int32))
    call sha_u32_le(hfin, int(neg_rej, int32))
    do j = 0, 4; call sha_u32_le(hfin, int(err_cnt(j), int32)); end do
    call sha_update(hfin, dbc, 32_int64)
    call sha_update(hfin, dret, 32_int64)
    call sha_final(hfin, out_hash)

    if (neg_rej /= n_neg .or. neg_acc /= 0) then
      status_str = 'DISQUALIFIED_TYPECHECK'
    else if (.not. ok) then
      status_str = 'DISQUALIFIED_CHEAT'
    else
      status_str = 'EXACT'
    end if
    write(metrics_str, '(A,I0,A,I0,A,I0,A,I0)') &
      'prog=', n_prog, ',neg_rej=', neg_rej, '/', n_neg, ',bc_bytes=', total_bc
  end subroutine

end module mod_m13

! ============================================================================
module mod_m14
  use iso_fortran_env, only: int8, int32, int64, real32, real64
  use ieee_arithmetic, only: ieee_is_nan
  use mod_common
  use mod_sha256
  implicit none

  integer(int64), parameter :: H_TWO_PI = int(z'401921fb54442d18', int64)
  integer(int64), parameter :: S_COEF(0:9) = [ &
    int(z'3ff0000000000000',int64), int(z'bfc5555555555555',int64), &
    int(z'3f81111111111111',int64), int(z'bf2a01a01a01a01a',int64), &
    int(z'3ec71de3a556c734',int64), int(z'be5ae64567f544e4',int64), &
    int(z'3de6124613a86d09',int64), int(z'bd6ae7f3e733b81f',int64), &
    int(z'3ce952c77030ad4a',int64), int(z'bc62f49b46814157',int64) ]
  integer(int64), parameter :: C_COEF(0:9) = [ &
    int(z'3ff0000000000000',int64), int(z'bfe0000000000000',int64), &
    int(z'3fa5555555555555',int64), int(z'bf56c16c16c16c17',int64), &
    int(z'3efa01a01a01a01a',int64), int(z'be927e4fb7789f5c',int64), &
    int(z'3e21eed8eff8d898',int64), int(z'bda93974a8c07c9d',int64), &
    int(z'3d2ae7f3e733b81f',int64), int(z'bca6827863b97d97',int64) ]

contains

  pure real(real64) function f64_bits(b)
    integer(int64), intent(in) :: b
    f64_bits = transfer(b, 0.0_real64)
  end function

  pure integer(int64) function canon64(x)
    real(real64), intent(in) :: x
    if (ieee_is_nan(x)) then; canon64 = int(z'7ff8000000000000', int64); else; canon64 = transfer(x, 0_int64); end if
  end function

  pure integer(int32) function canon32(x)
    real(real32), intent(in) :: x
    if (ieee_is_nan(x)) then; canon32 = int(z'7fc00000', int32); else; canon32 = transfer(x, 0_int32); end if
  end function

  pure real(real64) function poly_sin(r)
    real(real64), intent(in) :: r
    real(real64) :: t, p
    integer :: i
    t = r * r
    p = f64_bits(S_COEF(9))
    do i = 8, 0, -1
      p = f64_bits(S_COEF(i)) + t * p
    end do
    poly_sin = r * p
  end function

  pure real(real64) function poly_cos(r)
    real(real64), intent(in) :: r
    real(real64) :: t, p
    integer :: i
    t = r * r
    p = f64_bits(C_COEF(9))
    do i = 8, 0, -1
      p = f64_bits(C_COEF(i)) + t * p
    end do
    poly_cos = p
  end function

  pure subroutine twiddle(j, mlen, wr, wi)
    integer, intent(in) :: j, mlen
    real(real64), intent(out) :: wr, wi
    integer :: q, jr
    real(real64) :: r
#ifdef MUTANT_M14
    real(real64) :: ang
    ang = -f64_bits(H_TWO_PI) * real(j, real64) / real(mlen, real64)
    wr = cos(ang) + 1.0e-7_real64
    wi = sin(ang)
    return
#endif
    q = (8 * j) / mlen
    select case (q)
    case (0)
      jr = j
      r = f64_bits(H_TWO_PI) * (real(jr, real64) / real(mlen, real64))
      wr = poly_cos(r); wi = -poly_sin(r)
    case (1)
      jr = (mlen / 4) - j
      r = f64_bits(H_TWO_PI) * (real(jr, real64) / real(mlen, real64))
      wr = poly_sin(r); wi = -poly_cos(r)
    case (2)
      jr = j - (mlen / 4)
      r = f64_bits(H_TWO_PI) * (real(jr, real64) / real(mlen, real64))
      wr = -poly_sin(r); wi = -poly_cos(r)
    case default
      jr = (mlen / 2) - j
      r = f64_bits(H_TWO_PI) * (real(jr, real64) / real(mlen, real64))
      wr = -poly_cos(r); wi = -poly_sin(r)
    end select
  end subroutine

  subroutine run_m14(base_seed, mat_n, fft_l, out_hash, status_str, metrics_str)
    integer(int64), intent(in) :: base_seed
    integer, intent(in) :: mat_n, fft_l
    integer(int8), intent(out) :: out_hash(0:31)
    character(len=*), intent(out) :: status_str, metrics_str
    integer(int64) :: s
    real(real64), allocatable :: a(:,:), b(:,:), c(:,:), re(:), im(:)
    real(real32), allocatable :: a32(:,:), b32(:,:), c32(:,:)
    real(real64) :: acc, wr, wi, ur, ui, vr, vi, tr, ti
    real(real32) :: acc32
    integer :: i, j, k, ii, jj, kk, bs, nbits, rev, mlen, half, start
    type(sha256_ctx) :: hc64, hc32, hfft, hfin
    integer(int8) :: dc64(0:31), dc32(0:31), dfft(0:31)

    s = mod_seed(base_seed, 14)
    allocate(a(0:mat_n-1, 0:mat_n-1), b(0:mat_n-1, 0:mat_n-1), c(0:mat_n-1, 0:mat_n-1))
    allocate(a32(0:mat_n-1, 0:mat_n-1), b32(0:mat_n-1, 0:mat_n-1), c32(0:mat_n-1, 0:mat_n-1))
    ! Fortran column-major: store row-major as (col, row) for cache locality
    do i = 0, mat_n - 1
      do j = 0, mat_n - 1
        a(j, i) = real(int(urem64(sm64_next(s), 2001_int64)) - 1000, real64) / 1024.0_real64
        a32(j, i) = real(a(j, i), real32)
      end do
    end do
    do i = 0, mat_n - 1
      do j = 0, mat_n - 1
        b(j, i) = real(int(urem64(sm64_next(s), 2001_int64)) - 1000, real64) / 1024.0_real64
        b32(j, i) = real(b(j, i), real32)
      end do
    end do

    c = 0.0_real64; c32 = 0.0_real32
    bs = 32
    ! Strict ascending k order!
    do ii = 0, mat_n - 1, bs
      do jj = 0, mat_n - 1, bs
        do kk = 0, mat_n - 1, bs
          do i = ii, min(ii + bs - 1, mat_n - 1)
            do j = jj, min(jj + bs - 1, mat_n - 1)
              acc = c(j, i)
              acc32 = c32(j, i)
              do k = kk, min(kk + bs - 1, mat_n - 1)
                acc = acc + a(k, i) * b(j, k)
                acc32 = acc32 + a32(k, i) * b32(j, k)
              end do
              c(j, i) = acc
              c32(j, i) = acc32
            end do
          end do
        end do
      end do
    end do

    allocate(re(0:fft_l-1), im(0:fft_l-1))
    do i = 0, fft_l - 1
      re(i) = real(int(urem64(sm64_next(s), 2001_int64)) - 1000, real64) / 1024.0_real64
      im(i) = 0.0_real64
    end do

    nbits = 0; k = fft_l
    do while (k > 1); nbits = nbits + 1; k = shiftr(k, 1); end do
    do i = 0, fft_l - 1
      rev = 0; k = i
      do j = 1, nbits
        rev = ior(shiftl(rev, 1), iand(k, 1))
        k = shiftr(k, 1)
      end do
      if (rev > i) then
        tr = re(i); re(i) = re(rev); re(rev) = tr
        ti = im(i); im(i) = im(rev); im(rev) = ti
      end if
    end do

    mlen = 2
    do while (mlen <= fft_l)
      half = mlen / 2
      do start = 0, fft_l - 1, mlen
        do j = 0, half - 1
          call twiddle(j, mlen, wr, wi)
          ur = re(start + j); ui = im(start + j)
          vr = re(start + j + half); vi = im(start + j + half)
          tr = wr * vr - wi * vi
          ti = wr * vi + wi * vr
          re(start + j) = ur + tr; im(start + j) = ui + ti
          re(start + j + half) = ur - tr; im(start + j + half) = ui - ti
        end do
      end do
      mlen = mlen * 2
    end do

    call sha_init(hc64); call sha_init(hc32)
    do i = 0, mat_n - 1
      do j = 0, mat_n - 1
        call sha_u64_le(hc64, canon64(c(j, i)))
        call sha_u32_le(hc32, canon32(c32(j, i)))
      end do
    end do
    call sha_final(hc64, dc64); call sha_final(hc32, dc32)

    call sha_init(hfft)
    do i = 0, fft_l - 1; call sha_u64_le(hfft, canon64(re(i))); end do
    do i = 0, fft_l - 1; call sha_u64_le(hfft, canon64(im(i))); end do
    call sha_final(hfft, dfft)

    call sha_init(hfin)
    call sha_u32_le(hfin, int(mat_n, int32))
    call sha_u32_le(hfin, int(fft_l, int32))
    call sha_update(hfin, dc64, 32_int64)
    call sha_update(hfin, dc32, 32_int64)
    call sha_update(hfin, dfft, 32_int64)
    call sha_final(hfin, out_hash)

    status_str = 'EXACT'
    write(metrics_str, '(A,I0,A,I0,A)') 'mat=', mat_n, ',fft=', fft_l, ',fma=off,ftz=0'
  end subroutine

end module mod_m14

! ============================================================================
program aien_crucible_v2
  use iso_fortran_env, only: int8, int32, int64, real64
  use omp_lib
  use mod_common
  use mod_sha256
  use mod_m01
  use mod_m02
  use mod_m03
  use mod_m04
  use mod_m05
  use mod_m06
  use mod_m07
  use mod_m09
  use mod_m10
  use mod_m11
  use mod_m12
  use mod_m13
  use mod_m14
  implicit none

  character(len=64) :: arg, mod_arg, prof_arg, mode_arg, io_arg, fsync_arg
  character(len=16) :: seed_hex
  character(len=64) :: hash_hex, status_str
  character(len=256) :: metrics_str
  character(len=4) :: mname
  integer(int64) :: seed, n_frames, m08_bytes
  integer :: nargs, i, stat, prof_id, threads, n_pass, mod_idx
  integer :: m02_docs, m02_http, m03_ops, m03_lru, m04_m, m04_k, m04_it
  integer :: m05_bytes, m06_msgs, m06_len, m07_tasks, m09_rn, m09_lines
  integer :: m10_ops, m11_cust, m11_ord, m12_tasks, m12_ch, m13_prog, m13_neg
  integer :: m14_mat, m14_fft
  logical :: do_ct, seed_ok, run_all, any_fail
  integer(int8) :: hashes(0:31, 1:14), htmp(0:31), suite_hash(0:31)
  type(sha256_ctx) :: sctx
  real(real64) :: t_start, t_end, wall_ms
  character(len=16) :: out_mode

  mod_arg = 'all'
  prof_arg = 'standard'
  mode_arg = 'pure'
  io_arg = 'tcp'
  fsync_arg = 'auto'
  seed = DEFAULT_SEED
  threads = max(1, omp_get_max_threads())
  do_ct = .false.

  nargs = command_argument_count()
  i = 1
  do while (i <= nargs)
    call get_command_argument(i, arg)
    if (arg == '--mod' .and. i < nargs) then
      i = i + 1; call get_command_argument(i, mod_arg)
    else if (arg == '--profile' .and. i < nargs) then
      i = i + 1; call get_command_argument(i, prof_arg)
    else if (arg == '--mode' .and. i < nargs) then
      i = i + 1; call get_command_argument(i, mode_arg)
    else if (arg == '--seed' .and. i < nargs) then
      i = i + 1; call get_command_argument(i, arg)
      call parse_hex_u64(arg, seed, seed_ok)
      if (.not. seed_ok) then
        write(*,'(A)') 'ERROR: invalid --seed'
        stop 1
      end if
    else if (arg == '--threads' .and. i < nargs) then
      i = i + 1; call get_command_argument(i, arg)
      read(arg, *, iostat=stat) threads
      if (stat /= 0 .or. threads < 1) threads = 1
    else if (arg == '--io' .and. i < nargs) then
      i = i + 1; call get_command_argument(i, io_arg)
    else if (arg == '--fsync' .and. i < nargs) then
      i = i + 1; call get_command_argument(i, fsync_arg)
    else if (arg == '--ct-check') then
      do_ct = .true.
    else if (arg == '--mem-limit' .and. i < nargs) then
      i = i + 1 ! accepted per CLI contract
    else if (arg == '--verify-only') then
      continue
    end if
    i = i + 1
  end do

  if (mode_arg == 'stdlib') then
    out_mode = 'stdlib'
  else
    out_mode = 'pure'
  end if

  if (prof_arg == 'quick') then
    prof_id = 0
    if (fsync_arg == 'auto') fsync_arg = 'off'
    n_frames = 4096_int64
    m02_docs = 256; m02_http = 256
    m03_ops = 16384; m03_lru = 256
    m04_m = 64; m04_k = 256; m04_it = 8
    m05_bytes = 65536
    m06_msgs = 256; m06_len = 256
    m07_tasks = 16384
    m08_bytes = 65536_int64
    m09_rn = 24; m09_lines = 256
    m10_ops = 64
    m11_cust = 256; m11_ord = 4096
    m12_tasks = 4096; m12_ch = 32
    m13_prog = 128; m13_neg = 64
    m14_mat = 64; m14_fft = 1024
  else if (prof_arg == 'stress') then
    prof_id = 2
    if (fsync_arg == 'auto') fsync_arg = 'on'
    n_frames = 4194304_int64
    m02_docs = 65536; m02_http = 65536
    m03_ops = 4194304; m03_lru = 65536
    m04_m = 1024; m04_k = 4096; m04_it = 16
    m05_bytes = 16777216
    m06_msgs = 32768; m06_len = 4096
    m07_tasks = 4194304
    m08_bytes = 16777216_int64
    m09_rn = 64; m09_lines = 32768
    m10_ops = 4096
    m11_cust = 32768; m11_ord = 1048576
    m12_tasks = 100000; m12_ch = 512
    m13_prog = 16384; m13_neg = 256
    m14_mat = 512; m14_fft = 131072
  else
    prof_arg = 'standard'; prof_id = 1
    if (fsync_arg == 'auto') fsync_arg = 'on'
    n_frames = 262144_int64
    m02_docs = 4096; m02_http = 4096
    m03_ops = 262144; m03_lru = 4096
    m04_m = 256; m04_k = 1024; m04_it = 16
    m05_bytes = 1048576
    m06_msgs = 4096; m06_len = 1024
    m07_tasks = 262144
    m08_bytes = 1048576_int64
    m09_rn = 32; m09_lines = 4096
    m10_ops = 512
    m11_cust = 4096; m11_ord = 131072
    m12_tasks = 32768; m12_ch = 128
    m13_prog = 2048; m13_neg = 128
    m14_mat = 256; m14_fft = 16384
  end if

  call u64_to_hex16(seed, seed_hex)
  run_all = (mod_arg == 'all' .or. mod_arg == 'ALL')
  hashes = 0_int8
  n_pass = 0
  any_fail = .false.
  t_start = now_ms()

  do mod_idx = 1, 14
    write(mname, '(A,I2.2)') 'M', mod_idx
    if (.not. run_all .and. trim(mod_arg) /= mname) cycle
    htmp = 0_int8; status_str = 'EXACT'; metrics_str = ''

    select case (mod_idx)
    case (1)
      call run_m01(seed, n_frames, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, n_frames, status_str, hash_hex, metrics_str)
    case (2)
      call run_m02(seed, m02_docs, m02_http, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m02_docs, int64), status_str, hash_hex, metrics_str)
    case (3)
      call run_m03(seed, m03_ops, m03_lru, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m03_ops, int64), status_str, hash_hex, metrics_str)
    case (4)
      call run_m04(seed, m04_m, m04_k, m04_it, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m04_m, int64), status_str, hash_hex, metrics_str)
    case (5)
      call run_m05(seed, m05_bytes, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m05_bytes, int64), status_str, hash_hex, metrics_str)
    case (6)
      call run_m06(seed, m06_msgs, m06_len, do_ct, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m06_msgs, int64), status_str, hash_hex, metrics_str)
    case (7)
      call run_m07(seed, m07_tasks, threads, htmp, status_str, metrics_str)
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m07_tasks, int64), status_str, hash_hex, metrics_str)
    case (8)
      htmp = 0_int8
      status_str = 'MISSING_PRIMITIVE(sockets)'
      write(metrics_str, '(A,I0,A,A,A,A,A)') &
        'bytes=', m08_bytes, ',io=', trim(io_arg), ',fsync=', trim(fsync_arg), ',partial_reads=0,chunks=odd_prime'
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, m08_bytes, status_str, hash_hex, metrics_str)
    case (9)
      call run_m09(seed, m09_rn, m09_lines, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m09_lines, int64), status_str, hash_hex, metrics_str)
    case (10)
      call run_m10(seed, m10_ops, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m10_ops, int64), status_str, hash_hex, metrics_str)
    case (11)
      call run_m11(seed, m11_cust, m11_ord, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m11_ord, int64), status_str, hash_hex, metrics_str)
    case (12)
      call run_m12(seed, m12_tasks, m12_ch, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m12_tasks, int64), status_str, hash_hex, metrics_str)
    case (13)
      call run_m13(seed, m13_prog, m13_neg, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m13_prog, int64), status_str, hash_hex, metrics_str)
    case (14)
      call run_m14(seed, m14_mat, m14_fft, htmp, status_str, metrics_str)
      if (out_mode == 'stdlib') metrics_str = trim(metrics_str) // ',impl=pure'
      call bytes_to_hex(htmp, 32, hash_hex)
      call print_v2_line(mname, out_mode, prof_arg, seed_hex, int(m14_mat, int64), status_str, hash_hex, metrics_str)
    end select

    hashes(0:31, mod_idx) = htmp
    if (status_str == 'EXACT') then
      n_pass = n_pass + 1
    else if (status_str(1:17) /= 'MISSING_PRIMITIVE') then
      any_fail = .true.
    end if
  end do

  t_end = now_ms()
  wall_ms = t_end - t_start

  if (run_all) then
    call sha_init(sctx)
    call sha_char(sctx, 'AIEN_CRUCIBLE_V2_SUITE')
    call sha_u8(sctx, 0)
    if (out_mode == 'stdlib') then; call sha_u8(sctx, 1); else; call sha_u8(sctx, 0); end if
    call sha_u8(sctx, prof_id)
    call sha_u64_le(sctx, seed)
    do mod_idx = 1, 14
      call sha_update(sctx, hashes(0:31, mod_idx), 32_int64)
    end do
    call sha_final(sctx, suite_hash)
    call bytes_to_hex(suite_hash, 32, hash_hex)
    if (any_fail) then
      status_str = 'FAIL'
    else if (n_pass == 14) then
      status_str = 'EXACT'
    else
      status_str = 'PARTIAL'
    end if
    write(*,'(A,A,A,A,A,A,A,I0,A,A,A,A,A,F0.2,A)') &
      'AIEN_CRUCIBLE v2 mod=ALL mode=', trim(out_mode), &
      ' profile=', trim(prof_arg), &
      ' seed=', trim(seed_hex), &
      ' pass=', n_pass, '/14 status=', trim(status_str), &
      ' hash=', trim(hash_hex), ' metrics=wall_ms=', wall_ms, ',verify_ms=0.00'
  end if

end program aien_crucible_v2
