// Standalone executable only. Measure requested C++ heap bytes, excluding
// allocator bookkeeping, the R process, and the pre-generated input.
#include <cstddef>
#include <cstdlib>
#include <cstdio>
#include <new>
#include "store.hpp"

struct alignas(std::max_align_t) Header { std::size_t bytes; };
static std::size_t live, peak, calls;

void* operator new(std::size_t n) {
  if (n > SIZE_MAX - sizeof(Header)) throw std::bad_alloc();
  auto p = static_cast<Header*>(std::malloc(sizeof(Header) + n));
  if (!p) throw std::bad_alloc();
  p->bytes = n;
  live += n;
  ++calls;
  if (live > peak) peak = live;
  return p + 1;
}
void operator delete(void* p) noexcept {
  if (!p) return;
  auto h = static_cast<Header*>(p) - 1;
  live -= h->bytes;
  std::free(h);
}
void operator delete(void* p, std::size_t) noexcept { ::operator delete(p); }
void* operator new[](std::size_t n) { return ::operator new(n); }
void operator delete[](void* p) noexcept { ::operator delete(p); }
void operator delete[](void* p, std::size_t) noexcept { ::operator delete(p); }

int main() {
  for (int n : {100, 10000, 100000}) {
    std::vector<std::string> input;
    for (int i = 1; i <= n; ++i) {
      char buf[32];
      std::snprintf(buf, sizeof(buf), "k%05d", i);
      input.emplace_back(buf);
    }
    const auto base = live;
    peak = base;
    calls = 0;
    {
      Store counts;
      for (const auto& k : input) ++counts.count(counts.find_or_add(k));
      if (counts.map.size() != input.size()) return 1;
      std::printf("%d,%zu,%zu,%zu,", n, calls, live-base, peak-base);
      calls = 0;
      peak = live;
      Store pending;
      for (const auto& k : input) ++pending.count(pending.find_or_add(k, &counts));
      for (const auto& kv : pending.map) counts.set(kv.first, pending.get(kv.second));
      std::printf("%zu,%zu\n", calls, peak-base);
    }
    if (live != base) return 2;
  }
}
