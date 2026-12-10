// PP implementation of the helpers declared in ppi/pp_misc.ppi.
extern func srand :: (seed :: uint32) -> void;
extern func rand :: () -> int32;
extern func time :: (out :: ptr[int64]) -> int64;

func pp_seed_unsafe_rand :: () -> void {
    srand(time(nullptr[int64]) as uint32);
}

func pp_unsafe_rand :: () -> int32 {
    return rand();
}
