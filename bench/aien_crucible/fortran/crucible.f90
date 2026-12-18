! AIEN Crucible v1.0 - Fortran 2008 competitor (zero external libraries).
! Compile: gfortran -O3 -fno-range-check -o crucible_fortran crucible.f90
program aien_crucible
  use iso_fortran_env, only: int64, int32, int8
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

  integer(int64), parameter :: C_GAMMA = int(z'9e3779b97f4a7c15', int64)
  integer(int64), parameter :: C_M1    = int(z'bf58476d1ce4e5b9', int64)
  integer(int64), parameter :: C_M2    = int(z'94d049bb133111eb', int64)
  integer(int64), parameter :: C_OVF   = int(z'fffffffffffffff8', int64)
  integer(int64), parameter :: C_ALL1  = int(z'ffffffffffffffff', int64)
  integer(int64), parameter :: E2M1(0:15) = [ &
    0_int64, 2_int64, 4_int64, 6_int64, 8_int64, 12_int64, 16_int64, 24_int64, &
    0_int64,-2_int64,-4_int64,-6_int64,-8_int64,-12_int64,-16_int64,-24_int64 ]

  character(len=64) :: arg
  integer(int64) :: n_frames, seed, w0, wv, f, wi, i, j, k, u, cur, cnode, clen
  integer(int64) :: m_valid, f_ovf, f_oob, f_tag, f_cyc, s5_gh, s6_xor
  integer(int64) :: hdr_off, hdr_len, hdr_tag, hdr_end, bp, rans, rpos, rend, s1
  integer(int64) :: flg, nib, q, r4, rice, rlow, sym, db, pv, mv, sc, cls, p, b, eqv, xv, xh, ph, mh, s3
  integer(int64) :: shft, dot, base, pb, j0, j1, a0, a1, qv, pv4, s4, sp, vo, n_blks, leaf_bytes, idx
  integer(int64) :: peq(0:255)
  integer(int64) :: pay(0:255), dec(0:15)
  integer(int64), allocatable :: key_hi(:), key_lo(:), g_next(:), g_stk(:)
  integer(int8), allocatable :: g_state(:)
  integer(int32), allocatable :: sh_leaf(:)
  integer(int32) :: blk(0:1023), root(0:31)
  integer :: stat
  character(len=64) :: hex_str
  character(len=16), parameter :: HEX = '0123456789abcdef'

  n_frames = 262144_int64
  if (command_argument_count() >= 1) then
    call get_command_argument(1, arg)
    read(arg, *, iostat=stat) n_frames
    if (stat /= 0 .or. n_frames <= 0) n_frames = 262144_int64
  end if

  seed = int(z'4149454e43525543', int64)
  do i = 0, 255
    seed = seed + C_GAMMA
    peq(i) = sm64_mix(seed)
  end do

  allocate(key_hi(0:n_frames-1), key_lo(0:n_frames-1))
  allocate(g_next(0:n_frames-1), g_state(0:n_frames-1), g_stk(0:n_frames-1))

  m_valid = 0; f_ovf = 0; f_oob = 0; f_tag = 0

  do f = 0, n_frames - 1
    seed = seed + C_GAMMA
    w0 = sm64_mix(seed)
    do wi = 0, 30
      seed = seed + C_GAMMA
      wv = sm64_mix(seed)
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

    if (ult64(C_ALL1 - hdr_len, hdr_off)) then
      f_ovf = f_ovf + 1; cycle
    end if
    hdr_end = hdr_off + hdr_len
    if (hdr_end > 248_int64) then
      f_oob = f_oob + 1; cycle
    end if
    if (hdr_tag >= 4_int64) then
      f_tag = f_tag + 1; cycle
    end if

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

  n_blks = (m_valid + 63_int64) / 64_int64
  leaf_bytes = 64_int64 + n_blks * 32_int64
  allocate(sh_leaf(0:leaf_bytes-1))
  call put_u64_le32(sh_leaf, 0_int64,  n_frames)
  call put_u64_le32(sh_leaf, 8_int64,  m_valid)
  call put_u64_le32(sh_leaf, 16_int64, f_ovf)
  call put_u64_le32(sh_leaf, 24_int64, f_oob)
  call put_u64_le32(sh_leaf, 32_int64, f_tag)
  call put_u64_le32(sh_leaf, 40_int64, f_cyc)
  call put_u64_le32(sh_leaf, 48_int64, s5_gh)
  call put_u64_le32(sh_leaf, 56_int64, s6_xor)

  do b = 0, n_blks - 1
    base = b * 64_int64
    do j = 0, 63
      idx = base + j
      if (idx < m_valid) then
        call put_u64_le32(blk, j*16_int64, key_hi(idx))
        call put_u64_le32(blk, j*16_int64 + 8_int64, key_lo(idx))
      else
        blk(j*16:j*16+15) = 0
      end if
    end do
    call sha256_bytes(blk, 1024_int64, sh_leaf(64 + b*32 : 64 + b*32 + 31))
  end do
  call sha256_bytes(sh_leaf, leaf_bytes, root)

  do i = 0, 31
    hex_str(i*2+1:i*2+1) = HEX(shiftr(root(i), 4)+1 : shiftr(root(i), 4)+1)
    hex_str(i*2+2:i*2+2) = HEX(iand(root(i), 15)+1  : iand(root(i), 15)+1)
  end do
  write(*,'(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,A)') &
    'AIEN_CRUCIBLE v1 n=', n_frames, ' valid=', m_valid, ' ovf=', f_ovf, &
    ' oob=', f_oob, ' tag=', f_tag, ' cyc=', f_cyc, ' root=', hex_str

contains

  pure logical function ult64(a, b)
    integer(int64), intent(in) :: a, b
    integer(int64), parameter :: SIGN = int(z'8000000000000000', int64)
    ult64 = ieor(a, SIGN) < ieor(b, SIGN)
  end function

  pure integer(int64) function urem64(x, m)
    integer(int64), intent(in) :: x, m
    integer(int64) :: q, r
    if (x >= 0_int64) then
      urem64 = mod(x, m)
    else
      q = shiftr(x, 1) / m
      r = x - (q * 2_int64) * m
      do while (r < 0_int64 .or. r >= m)
        r = r - m
      end do
      urem64 = r
    end if
  end function

  pure integer(int64) function sm64_mix(z0)
    integer(int64), intent(in) :: z0
    integer(int64) :: z
    z = ieor(z0, shiftr(z0, 30)) * C_M1
    z = ieor(z, shiftr(z, 27)) * C_M2
    sm64_mix = ieor(z, shiftr(z, 31))
  end function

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

  pure subroutine put_u64_le32(arr, off, v)
    integer(int32), intent(inout) :: arr(0:*)
    integer(int64), intent(in) :: off, v
    integer :: i
    do i = 0, 7
      arr(off + i) = int(iand(shiftr(v, i*8), 255_int64), int32)
    end do
  end subroutine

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

  pure integer(int32) function rotr32(x, n)
    integer(int32), intent(in) :: x
    integer, intent(in) :: n
    rotr32 = ior(shiftr(x, n), shiftl(x, 32 - n))
  end function

  subroutine sha256_compress(h, blk, boff)
    integer(int32), intent(inout) :: h(0:7)
    integer(int32), intent(in) :: blk(0:*)
    integer(int64), intent(in) :: boff
    integer(int32) :: w(0:63), a, b, c, d, e, f, g, hv, s0, s1, ch, t1, maj, t2
    integer :: i
    do i = 0, 15
      w(i) = ior(ior(shiftl(blk(boff+i*4), 24), shiftl(blk(boff+i*4+1), 16)), &
                 ior(shiftl(blk(boff+i*4+2), 8), blk(boff+i*4+3)))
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

  subroutine sha256_bytes(dat, n, out)
    integer(int32), intent(in) :: dat(0:*)
    integer(int64), intent(in) :: n
    integer(int32), intent(out) :: out(0:31)
    integer(int32) :: h(0:7), pad(0:127)
    integer(int64) :: full, rem, blks, bits, lp, i
    h = [ int(z'6a09e667',int32), int(z'bb67ae85',int32), int(z'3c6ef372',int32), int(z'a54ff53a',int32), &
          int(z'510e527f',int32), int(z'9b05688c',int32), int(z'1f83d9ab',int32), int(z'5be0cd19',int32) ]
    full = n / 64_int64
    do i = 0, full - 1
      call sha256_compress(h, dat, i * 64_int64)
    end do
    pad = 0
    rem = iand(n, 63_int64)
    do i = 0, rem - 1
      pad(i) = dat(full * 64_int64 + i)
    end do
    pad(rem) = 128
    if (rem >= 56) then; blks = 2; else; blks = 1; end if
    bits = n * 8_int64
    lp = blks * 64_int64 - 8_int64
    do i = 0, 7
      pad(lp + i) = int(iand(shiftr(bits, int((7-i)*8)), 255_int64), int32)
    end do
    do i = 0, blks - 1
      call sha256_compress(h, pad, i * 64_int64)
    end do
    do i = 0, 7
      out(i*4)   = iand(shiftr(h(i), 24), 255)
      out(i*4+1) = iand(shiftr(h(i), 16), 255)
      out(i*4+2) = iand(shiftr(h(i), 8),  255)
      out(i*4+3) = iand(h(i), 255)
    end do
  end subroutine

end program aien_crucible
