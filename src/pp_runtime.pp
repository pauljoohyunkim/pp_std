// PP implementation of the runtime helpers declared in ppi/pp_runtime.ppi.
//
// pp_get_argv returns the `pp_list` header by value; it has the same layout as the compiler's `[string]`
// (see pp_std_types_internal.ppi), so callers declared with `-> [string]` receive it unchanged.
extern func abort :: () -> void;
extern func strlen :: (str :: ptr[const uint8]) -> usize;
extern func malloc :: (size :: usize) -> ptr[void];
extern func calloc :: (count :: usize, size :: usize) -> ptr[void];
extern func memcpy :: (dest :: ptr[void], src :: ptr[const void], n :: usize) -> ptr[void];
extern func free :: (block :: ptr[void]) -> void;
extern func system :: (command :: ptr[const uint8]) -> int32;
// These externs mirror the libc prototypes (char* is ptr[uint8], void* is ptr[void]); callers cast.

func pp_abort :: () -> void {
    abort();
}

// Copies argv into an owned list of strings. Every element is a malloc'd, NUL-terminated copy so it is still
// usable as a C string; dropping the list only needs free(). Allocation failure aborts the process.
func pp_get_argv :: (argc :: int32, argv :: ptr[ptr[uint8]]) -> pp_list {
    let arg_list :: pp_list;
    if (argc <= 0 || argv == nullptr[ptr[uint8]]) { return arg_list; }

    let count :: usize = argc as usize;
    let str_arr :: ptr[pp_string] = calloc(count, sizeof(pp_string)) as ptr[pp_string];
    if (str_arr == nullptr[pp_string]) { abort(); }

    for (let i :: usize = 0uz; i < count; i = i + 1uz) {
        let arg_len :: usize = 0uz;
        if (argv[i] != nullptr[uint8]) { arg_len = strlen(argv[i] as ptr[const uint8]); }

        let buffer :: ptr[uint8] = malloc(arg_len + 1uz) as ptr[uint8];
        if (buffer == nullptr[uint8]) { abort(); }
        if (arg_len > 0uz) { memcpy(buffer as ptr[void], argv[i] as ptr[const void], arg_len); }
        buffer[arg_len] = 0uss;

        str_arr[i].strptr = buffer as ptr[const uint8];
        str_arr[i].len = arg_len;
    }

    arg_list.data = str_arr as ptr[void];
    arg_list.len = count;
    arg_list.cap = count;
    arg_list.elem_size = sizeof(pp_string);
    return arg_list;
}

func pp_system :: (command :: ptr[const pp_string]) -> int32 {
    if (command == nullptr[const pp_string] || ($command).strptr == nullptr[const uint8]) {
        return system(nullptr[const uint8]);
    }

    let len :: usize = ($command).len;
    let buffer :: ptr[uint8] = malloc(len + 1uz) as ptr[uint8];
    if (buffer == nullptr[uint8]) { return -1; }
    buffer[len] = 0uss;
    if (len > 0uz) { memcpy(buffer as ptr[void], ($command).strptr as ptr[const void], len); }

    let ret :: int32 = system(buffer as ptr[const uint8]);
    free(buffer as ptr[void]);
    return ret;
}
