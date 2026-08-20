
from collections import defaultdict

class Cache:
    def __init__(self, name):
        self.name = name
        self.total_delay = 0
        self.delay_log = {}
        self.r_active = 0
        self.w_active = 0

    def add_delay(self, reason, cycles):
        self.total_delay += cycles
        if reason not in self.delay_log:
            self.delay_log[reason] = {
                "delay": 0,
                "count": 0
            }
        self.delay_log[reason]["delay"] += cycles
        self.delay_log[reason]["count"] += 1

    def add_activity(self, r, w):
        self.r_active += r
        self.w_active += w

    def fetch(self, s):
        raise NotImplementedError

    def report_delay(self):
        print(f"[{self.name}] total delay = {self.total_delay} cycles")
        for reason in self.delay_log:
            print(f"  {reason}: {self.delay_log[reason]["count"]}x, {self.delay_log[reason]["delay"]}")
        print()


class ICache(Cache):
    def __init__(self, size = 128, block_size = 16, burst = 32):
        super().__init__(f"I-Cache s{size} b{burst}")
        self.size    = size
        self.s_block = block_size
        self.burst   = burst
        self.cache   = [None] * self.size

        # Prefetch all 128 entries
        #self.add_delay("prefetch", 128 + 256)
        #self.add_activity(0, 128)
#
        #for addr in range(128):
        #    idx = addr % self.size
        #    self.cache[idx] = addr

    def fetch(self, s):
        addr = int(s)
        idx = addr % self.size

        self.add_activity(1, 0)

        if self.cache[idx] != addr:
            self.add_delay(f"cache miss", 128 + 2 * self.burst)
            self.add_activity(0, self.burst)

            block_base = (addr // self.s_block) * self.s_block
            for a in range(block_base, block_base + self.burst):
                self.cache[a % self.size] = a

class DCache(Cache):
    def __init__(self, size = 256, block_size = 16):
        super().__init__(f"D-Cache s{size} b{block_size}")
        self.size = size
        self.block_size = block_size
        self.cache = [None] * self.size

    def fetch(self, s):
        s = s.strip()

        if s == "wb":
            return
        
        op, addr_str = s.split()
        addr = int(addr_str)

        block_base = (addr // self.block_size) * self.block_size
        #block_base = addr
        idx = block_base % self.size

        if op == "st":
            self.add_delay(f"write", 512)

        if op == "ld":
            self.add_activity(1, 0)
            
            if self.cache[idx] != block_base:
                self.add_delay(f"read miss", 512 + self.block_size)
                self.add_activity(0, self.block_size)

                for a in range(block_base, block_base + self.block_size):
                    self.cache[a % self.size] = a

class DCache_MD(Cache):
    def __init__(self, cache_size = 128, block_size = 32, burst = 64):
        super().__init__(f"D-Cache MDirty s{cache_size} p{block_size} b{burst}")
        self.size    = cache_size
        self.n_block = cache_size // block_size
        self.s_block = block_size
        self.burst   = burst

        self.cache = [None] * self.n_block

    def fetch(self, s):
        s = s.strip()

        if s == "wb":
            self.writeback_all()
            return
        
        op, addr_str = s.split()
        addr = int(addr_str)

        block_base = (addr // self.s_block) * self.s_block
        idx = (block_base // self.s_block) % self.n_block

        entry = self.cache[idx]
        hit = entry is not None and entry["tag"] == block_base

        self.add_activity(1, 0)

        if op == "ld":
            if not hit:
                self.add_delay(f"read miss", 512 + 2 * self.burst)
                self.add_activity(0, self.burst)

                for _ in range(self.burst // self.s_block):
                    self._writeback_if_dirty(idx)

                    self.cache[idx] = {
                        "dirty": False,
                        "tag"  : block_base
                    }
                    idx = (idx + 1) % self.n_block
                    block_base += self.s_block

        elif op == "st":
            if hit:
                # write hit: mark dirty, no immediate delay
                entry["dirty"] = True
            else:
                # write miss: no block fetch, just write to memory
                self.add_delay(f"write miss", 512)

        else:
            raise ValueError(f"Unknown data operation: {op}")

        #print(op, addr, block_base, idx, hit)
        #print(self.cache)

    def _writeback_if_dirty(self, idx):
        entry = self.cache[idx]

        if entry is not None and entry["dirty"]:
            self.add_delay(f"write back dirty", 512 + 2 * self.s_block)
            self.add_activity(self.s_block, 0)
            entry["dirty"] = False

    def writeback_all(self):
        for idx, entry in enumerate(self.cache):
            if entry is not None and entry["dirty"]:
                self.add_delay(f"force write back dirty", 512 + 2 * self.s_block)
                self.add_activity(self.s_block, 0)
                entry["dirty"] = False

class DCache_SD(Cache):
    def __init__(self, cache_size = 128, block_size = 32, burst = 64):
        super().__init__(f"D-Cache SDirty s{cache_size} p{block_size} b{burst}")
        self.size    = cache_size
        self.n_block = cache_size // block_size
        self.s_block = block_size
        self.burst   = burst

        self.cache = [None] * self.n_block
        self.dirty = None

    def fetch(self, s):
        #print(s)
        s = s.strip()

        if s == "wb":
            self.writeback_all()
            return
        
        op, addr_str = s.split()
        addr = int(addr_str)

        block_base = (addr // self.s_block) * self.s_block
        idx = (block_base // self.s_block) % self.n_block

        entry = self.cache[idx]
        hit = entry is not None and entry["tag"] == block_base

        self.add_activity(1, 0)

        if op == "ld":
            if not hit:
                self.add_delay(f"read miss", 512 + 2 * self.burst)
                self.add_activity(0, self.burst)

                for _ in range(self.burst // self.s_block):
                    self._writeback_if_dirty(idx)

                    self.cache[idx] = {
                        "tag"  : block_base
                    }
                    idx = (idx + 1) % self.n_block
                    block_base += self.s_block

        elif op == "st":
            if False:
                self.add_delay(f"write miss", 512)
            else:
                if hit:
                    if self.dirty is None or self.dirty != idx:
                        if self.dirty is not None:
                            self.add_delay(f"write back dirty due to wrong block", 512 + 2 * self.s_block)
                            self.add_activity(self.s_block, 0)
                        self.dirty = idx
                    # write hit: mark dirty, no immediate delay
                else:
                    # write miss: no block fetch, just write to memory
                    self.add_delay(f"write miss", 512)

        else:
            raise ValueError(f"Unknown data operation: {op}")

        #print(op, addr, block_base, idx, hit)
        #print(self.cache)
        #print(self.dirty, self.cache)

    def _writeback_if_dirty(self, idx):
        if self.cache[idx] is not None and self.dirty == idx:
            self.add_delay(f"write back dirty", 512 + 2 * self.s_block)
            self.add_activity(self.s_block, 0)
            self.dirty = None

    def writeback_all(self):
        if self.dirty is not None and self.cache[self.dirty] is not None:
            self.add_delay(f"force write back", 512 + 2 * self.s_block)
            self.add_activity(self.s_block, 0)
            self.dirty = None


def read_lines(filename):
    with open(filename, "r") as f:
        return [line.strip() for line in f if line.strip()]

def report_caches(caches):
    print(f"{'Name':30} {'Delay':>12} {'R active':>12} {'W active':>12}")
    print(f"---------------------------------------------------------------------")
    for cache in caches:
        print(f"{cache.name:30} {cache.total_delay:12} {cache.r_active:12} {cache.w_active:12}")


def main():
    inst1 = read_lines("access/inst1.txt")
    inst2 = read_lines("access/inst2.txt")
    data = read_lines("access/data.txt")

    icaches1 = [ICache(32, 16, 32)]
    icaches2 = [ICache(32, 16, 32)]
    dcaches  = [DCache_SD(128, 64, 64), DCache_MD(128, 64, 64), DCache(128, 64)]
    
    for icache1 in icaches1:
        for addr in inst1:
            icache1.fetch(addr)

    for icache2 in icaches2:
        for addr in inst2:
            icache2.fetch(addr)

    for dcache in dcaches:
        for op in data:
            dcache.fetch(op)

    icaches1[0].report_delay()
    icaches2[0].report_delay()
    dcaches[0].report_delay()
    dcaches[1].report_delay()

    report_caches(icaches1 + icaches2 + dcaches)
    #report_caches(dcaches)

if __name__ == "__main__":
    main()
