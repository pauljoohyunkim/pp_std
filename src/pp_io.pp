// PP implementation of the console print functions declared in ppi/pp_io.ppi.
//
// Everything goes through write(2) on fd 1 and nothing is buffered, so output keeps its call order and is
// visible immediately (the C versions needed fflush for that, and printf-based ones did not flush at all).
//
// Functions prefixed `pp_io_` are internal helpers. The language has no private linkage, so they are
// exported symbols, but they are deliberately not declared in any .ppi file or C header.
constant STDOUT :: int32 = 1;
extern func write :: (fildes :: int32, buf :: ptr[const void], nbyte :: usize) -> isize;

// Writes exactly n bytes of buf to fd, retrying after short writes.
// Returns false on the first failure (write error or no progress), true when everything was written.
func pp_io_write_exactly :: (fd :: int32, buf :: ptr[const uint8], n :: usize) -> bool {
    let done :: usize = 0uz;
    while (done < n) {
        let r :: isize = write(fd, @buf[done] as ptr[const void], n - done);
        if (r <= 0z) { return false; }
        done = done + (r as usize);
    }
    return true;
}

// Number of bytes before the NUL terminator.
func pp_io_c_str_len :: (str :: ptr[const uint8]) -> usize {
    let n :: usize = 0uz;
    while (str[n] != 0uss) { n = n + 1uz; }
    return n;
}

// Reverses the first n bytes of buf in place.
func pp_io_reverse_bytes :: (buf :: ptr[uint8], n :: usize) -> void {
    let i :: usize = 0uz;
    while (i < n / 2uz) {
        let tmp :: uint8 = buf[i];
        buf[i] = buf[n - 1uz - i];
        buf[n - 1uz - i] = tmp;
        i = i + 1uz;
    }
}

// Writes val in decimal followed by a NUL to out and returns the number of digits (NUL not counted).
// out must have room for at least 21 bytes (20 digits of uint64 max + NUL).
func pp_io_u64_to_c_str :: (val :: uint64, out :: ptr[uint8]) -> usize {
    let n :: usize = 0uz;
    let rest :: uint64 = val;
    if (rest == 0ul) {
        out[0uz] = '0';
        n = 1uz;
    }
    while (rest != 0ul) {
        out[n] = '0' + ((rest % 10ul) as uint8);
        rest = rest / 10ul;
        n = n + 1uz;
    }
    out[n] = 0uss;
    pp_io_reverse_bytes(out, n);
    return n;
}

// Same as above with a leading '-' for negatives. out must have room for at least 22 bytes.
func pp_io_i64_to_c_str :: (val :: int64, out :: ptr[uint8]) -> usize {
    if (val >= 0l) { return pp_io_u64_to_c_str(val as uint64, out); }
    out[0uz] = '-';
    // Negate in unsigned arithmetic so that the minimum int64 does not overflow.
    return 1uz + pp_io_u64_to_c_str(0ul - (val as uint64), @out[1uz]);
}

func pp_print_string :: (str :: ptr[const pp_string]) -> void {
    if (str == nullptr[const pp_string]) { return; }
    if (($str).len == 0uz) { return; }
    if (($str).strptr == nullptr[const uint8]) { return; }

    pp_io_write_exactly(STDOUT, ($str).strptr, ($str).len);
}

func pp_print_c_str :: (str :: ptr[const uint8]) -> void {
    if (str == nullptr[const uint8]) { return; }
    pp_io_write_exactly(STDOUT, str, pp_io_c_str_len(str));
}

func pp_print_char :: (c :: uint8) -> void {
    let buf :: [uint8 : 1u];
    buf[0uz] = c;
    pp_io_write_exactly(STDOUT, @buf[0uz] as ptr[const uint8], 1uz);
}

func pp_print_int64 :: (val :: int64) -> void {
    let buf :: [uint8 : 24u];
    let n :: usize = pp_io_i64_to_c_str(val, @buf[0uz]);
    pp_io_write_exactly(STDOUT, @buf[0uz] as ptr[const uint8], n);
}

func pp_print_uint64 :: (val :: uint64) -> void {
    let buf :: [uint8 : 24u];
    let n :: usize = pp_io_u64_to_c_str(val, @buf[0uz]);
    pp_io_write_exactly(STDOUT, @buf[0uz] as ptr[const uint8], n);
}

// Prints val with 6 decimals (rounded). Not an exact printf("%f"): magnitudes of 10^18 or more print as
// "huge" with their sign, and NaN / infinities print as "nan" / "inf" / "-inf".
func pp_print_float :: (val :: float) -> void {
    let nan_text :: [uint8 : 4u] = @"nan";
    let inf_text :: [uint8 : 4u] = @"inf";
    let huge_text :: [uint8 : 5u] = @"huge";
    if (val != val) { pp_print_c_str(@nan_text[0uz] as ptr[const uint8]); return; }

    let mag :: float = val;
    if (val < 0.0) {
        pp_print_char('-');
        mag = 0.0 - val;
    }
    if (mag - mag != 0.0) { pp_print_c_str(@inf_text[0uz] as ptr[const uint8]); return; }
    if (mag >= 1000000000000000000.0) { pp_print_c_str(@huge_text[0uz] as ptr[const uint8]); return; }

    let int_part :: uint64 = mag as uint64;
    let frac :: float = mag - (int_part as float);
    let frac6 :: uint64 = (frac * 1000000.0 + 0.5) as uint64;
    if (frac6 >= 1000000ul) {
        int_part = int_part + 1ul;
        frac6 = frac6 - 1000000ul;
    }
    pp_print_uint64(int_part);
    pp_print_char('.');

    // Zero-padded to exactly 6 digits.
    let digits :: [uint8 : 24u];
    let n :: usize = pp_io_u64_to_c_str(frac6, @digits[0uz]);
    let pad :: usize = 6uz - n;
    while (pad > 0uz) {
        pp_print_char('0');
        pad = pad - 1uz;
    }
    pp_io_write_exactly(STDOUT, @digits[0uz] as ptr[const uint8], n);
}

// ---- Raw file descriptors and stdio streams ----
//
// ABI level: a handle is just its underlying type, so PP_FD is int32 and PP_File is a FILE* (ptr[void]) here, and
// a borrowed `const H&` is a pointer to the slot holding it. The handle types themselves are declared in
// ppi/pp_io.ppi and only exist for PP callers.

extern func getchar :: () -> int32;
extern func close :: (fd :: int32) -> int32;
extern func read :: (fd :: int32, buf :: ptr[void], n :: usize) -> isize;
extern func lseek :: (fd :: int32, offset :: int64, whence :: int32) -> int64;
extern func fclose :: (stream :: ptr[void]) -> int32;
extern func fopen :: (path :: ptr[const uint8], mode :: ptr[const uint8]) -> ptr[void];
extern func fread :: (buf :: ptr[void], size :: usize, count :: usize, stream :: ptr[void]) -> usize;
extern func fwrite :: (buf :: ptr[const void], size :: usize, count :: usize, stream :: ptr[void]) -> usize;
extern func fflush :: (stream :: ptr[void]) -> int32;
extern func fseek :: (stream :: ptr[void], offset :: int64, whence :: int32) -> int32;
extern func ftell :: (stream :: ptr[void]) -> int64;
// open(2) is variadic in C; the optional mode is always passed here, which is a valid call on Linux targets.
extern func open :: (path :: ptr[const uint8], flags :: int32, mode :: uint32) -> int32;
extern func malloc :: (size :: usize) -> ptr[void];
extern func memcpy :: (dest :: ptr[void], src :: ptr[const void], n :: usize) -> ptr[void];
extern func free :: (block :: ptr[void]) -> void;

// Whence values: 0 = set, 1 = current, 2 = end (the PP_Whence enum).
func pp_io_whence_is_valid :: (whence :: int32) -> bool {
    return whence >= 0 && whence <= 2;
}

func pp_input_char :: () -> int32 {
    let c :: int32 = getchar();
    if (c < 0) { return -1; }
    return c;
}

func pp_fd_close :: (fd :: int32) -> void {
    close(fd);
}

func pp_fd_read :: (fd :: ptr[const int32], buf :: ptr[uint8], n :: usize) -> isize {
    if (fd == nullptr[const int32]) { return -1z; }
    let raw :: int32 = $fd;
    if (raw < 0 || buf == nullptr[uint8]) { return -1z; }
    if (n == 0uz) { return 0z; }
    return read(raw, buf as ptr[void], n);
}

func pp_fd_write :: (fd :: ptr[const int32], buf :: ptr[const uint8], n :: usize) -> isize {
    if (fd == nullptr[const int32]) { return -1z; }
    let raw :: int32 = $fd;
    if (raw < 0 || buf == nullptr[const uint8]) { return -1z; }
    if (n == 0uz) { return 0z; }
    return write(raw, buf as ptr[const void], n);
}

func pp_fd_seek :: (fd :: ptr[const int32], offset :: int64, whence :: int32) -> int64 {
    if (fd == nullptr[const int32]) { return -1l; }
    let raw :: int32 = $fd;
    if (raw < 0 || !pp_io_whence_is_valid(whence)) { return -1l; }
    return lseek(raw, offset, whence);
}

func pp_file_close :: (fp :: ptr[void]) -> void {
    if (fp == nullptr[void]) { return; }
    fclose(fp);
}

// Copies str into a freshly malloc'd NUL-terminated buffer (caller frees). Returns NULL if str is unusable
// (null, empty, no data) or allocation fails.
func pp_io_dup_c_str :: (str :: ptr[const pp_string]) -> ptr[uint8] {
    if (str == nullptr[const pp_string]) { return nullptr[uint8]; }
    if (($str).len == 0uz) { return nullptr[uint8]; }
    if (($str).strptr == nullptr[const uint8]) { return nullptr[uint8]; }

    let len :: usize = ($str).len;
    let buf :: ptr[uint8] = malloc(len + 1uz) as ptr[uint8];
    if (buf == nullptr[uint8]) { return nullptr[uint8]; }
    memcpy(buf as ptr[void], ($str).strptr as ptr[const void], len);
    buf[len] = 0uss;
    return buf;
}

// Returns the descriptor, or -1 on failure. The flag bits are small POSIX values that fit an int.
func pp_fd_open :: (str :: ptr[const pp_string], flags :: uint32, mode :: int32) -> int32 {
    let path :: ptr[uint8] = pp_io_dup_c_str(str);
    if (path == nullptr[uint8]) { return -1; }
    let fd :: int32 = open(path as ptr[const uint8], flags as int32, mode as uint32);
    free(path as ptr[void]);
    return fd;
}

// mode: 0 read, 1 write, 2 append, 3 read+write, 4 read+write truncate, 5 read+append (PP_File_OpenMode).
// Returns the FILE*, or NULL on failure or an unknown mode.
func pp_file_open :: (str :: ptr[const pp_string], mode :: uint32) -> ptr[void] {
    let m_rb :: [uint8 : 3u] = @"rb";
    let m_wb :: [uint8 : 3u] = @"wb";
    let m_ab :: [uint8 : 3u] = @"ab";
    let m_rbp :: [uint8 : 4u] = @"rb+";
    let m_wbp :: [uint8 : 4u] = @"wb+";
    let m_abp :: [uint8 : 4u] = @"ab+";

    let fmode :: ptr[const uint8] = nullptr[const uint8];
    if (mode == 0u) { fmode = @m_rb[0uz] as ptr[const uint8]; }
    else if (mode == 1u) { fmode = @m_wb[0uz] as ptr[const uint8]; }
    else if (mode == 2u) { fmode = @m_ab[0uz] as ptr[const uint8]; }
    else if (mode == 3u) { fmode = @m_rbp[0uz] as ptr[const uint8]; }
    else if (mode == 4u) { fmode = @m_wbp[0uz] as ptr[const uint8]; }
    else if (mode == 5u) { fmode = @m_abp[0uz] as ptr[const uint8]; }
    if (fmode == nullptr[const uint8]) { return nullptr[void]; }

    let path :: ptr[uint8] = pp_io_dup_c_str(str);
    if (path == nullptr[uint8]) { return nullptr[void]; }
    let fp :: ptr[void] = fopen(path as ptr[const uint8], fmode);
    free(path as ptr[void]);
    return fp;
}

func pp_file_read :: (fp :: ptr[const ptr[void]], buf :: ptr[uint8], n :: usize) -> usize {
    if (buf == nullptr[uint8] || fp == nullptr[const ptr[void]] || n == 0uz) { return 0uz; }
    if ($fp == nullptr[void]) { return 0uz; }
    return fread(buf as ptr[void], 1uz, n, $fp);
}

func pp_file_write :: (fp :: ptr[const ptr[void]], buf :: ptr[const uint8], n :: usize) -> usize {
    if (buf == nullptr[const uint8] || fp == nullptr[const ptr[void]] || n == 0uz) { return 0uz; }
    if ($fp == nullptr[void]) { return 0uz; }
    return fwrite(buf as ptr[const void], 1uz, n, $fp);
}

func pp_file_flush :: (fp :: ptr[const ptr[void]]) -> void {
    if (fp == nullptr[const ptr[void]]) { return; }
    if ($fp == nullptr[void]) { return; }
    fflush($fp);
}

func pp_file_seek :: (fp :: ptr[const ptr[void]], offset :: int64, whence :: int32) -> int64 {
    if (fp == nullptr[const ptr[void]] || !pp_io_whence_is_valid(whence)) { return -1l; }
    if ($fp == nullptr[void]) { return -1l; }
    return fseek($fp, offset, whence) as int64;
}

func pp_file_tell :: (fp :: ptr[const ptr[void]]) -> int64 {
    if (fp == nullptr[const ptr[void]]) { return -1l; }
    if ($fp == nullptr[void]) { return -1l; }
    return ftell($fp);
}
