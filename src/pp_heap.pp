// PP implementation of the heap allocator declared in ppi/pp_heap.ppi (a thin layer over the C heap).
//
// ABI level: PP_AllocBytes is a plain uint8* here, and a borrowed `PP_AllocBytes&` is a pointer to the slot
// holding it. The handle itself is declared in ppi/pp_heap.ppi for PP callers.
extern func malloc :: (size :: usize) -> ptr[void];
extern func calloc :: (count :: usize, size :: usize) -> ptr[void];
extern func realloc :: (block :: ptr[void], size :: usize) -> ptr[void];
extern func free :: (block :: ptr[void]) -> void;

func pp_alloc_bytes_allocate :: (n :: usize) -> ptr[uint8] {
    return malloc(n) as ptr[uint8];
}

func pp_alloc_bytes_clear_allocate :: (n :: usize) -> ptr[uint8] {
    return calloc(n, 1uz) as ptr[uint8];
}

// On failure the old block is left untouched and still owned by the slot.
func pp_alloc_bytes_reallocate :: (pab :: ptr[ptr[uint8]], n :: usize) -> int32 {
    let grown :: ptr[uint8] = realloc($pab as ptr[void], n) as ptr[uint8];
    if (grown == nullptr[uint8]) { return -1; }
    $pab = grown;
    return 0;
}

func pp_alloc_bytes_free :: (ab :: ptr[uint8]) -> void {
    free(ab as ptr[void]);
}
