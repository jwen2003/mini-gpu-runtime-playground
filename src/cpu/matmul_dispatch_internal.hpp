#pragma once

#include "matmul_dispatch.hpp"

namespace mini_gpu::dispatch {

// Build availability and host ISA support are independent of rule coverage.
struct Capabilities {
    MatmulProfile profile;
    bool sse4x16_built = false;
    bool sse_available = false;
};

struct RuleSet {
    MatmulProfile profile;
    // Consulted only for a matching profile and executable candidate. Returns
    // a rule ID with static storage, or an empty view for an uncovered shape.
    std::string_view (*match)(const MatmulDesc&) = nullptr;
};

struct Selection {
    MatmulPath path;
    MatmulFallback fallback;
    std::string_view rule_id{};
};

const Capabilities& host_capabilities();
Selection select(const MatmulDesc&, const Capabilities&, const RuleSet*);

// Shared validation and execution for public calls, tests, and benchmarks.
// Public callers pass no rules. A null trace skips the clock reads.
MatmulStatus run_with_rules(const MatmulDesc&, const MatmulOperands&, const RuleSet*,
                            MatmulTrace* = nullptr);

}  // namespace mini_gpu::dispatch
