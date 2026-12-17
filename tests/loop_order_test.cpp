#include "cancellation_cases.hpp"
#include "loop_order_cases.hpp"
#include "numerics_metrics.hpp"

#include <iostream>
#include <stdexcept>
#include <string>

using namespace mini_gpu;
using namespace mini_gpu::test;
using Vector = std::vector<float>;

void check(const std::string& name, const Vector& A, const Vector& B,
           size_t m, size_t n, size_t k) {
    const auto a = A, b = B;
    Vector strict(m * n), oracle(m * n);
    matmul_reference(A.data(), B.data(), oracle.data(), m, n, k);
    matmul_cpu_ikj(A.data(), B.data(), strict.data(), m, n, k);

    // Known losses of small terms in sequential FP32 are diagnostic, not
    // permission for an order to differ from the strict FP32 baseline.
    const bool probe = name != "random";
    const float expected = name == "alternating_cancellation" ? 0 :
                           name == "magnitude_mixed_cancellation" ? 1 :
                           name == "small_terms_between_large" ? 3 : 2;
    if (probe && strict.front() != expected) {
        throw std::runtime_error(name);
    }
    for (auto order : orders) {
        Vector C(m * n, -99);
        order.run(A.data(), B.data(), C.data(), m, n, k);
        const auto error = compare_outputs(C, oracle);
        const auto matches = compare_outputs(C, strict).bitwise_matches;
        std::cout << name << ',' << m << ',' << n << ',' << k << ',' << order.name
                  << ',' << matches << ',' << error.maximum_absolute_error
                  << ',' << error.maximum_relative_error << ',' << error.maximum_ulp_distance
                  << ',' << error.tolerance_failures << ',' << C.front() << ',' << oracle.front() << '\n';
        if (std::memcmp(A.data(), a.data(), A.size() * sizeof(float)) ||
            std::memcmp(B.data(), b.data(), B.size() * sizeof(float)) ||
            matches != C.size() || error.classification_mismatches ||
            error.tolerance_failures != (probe && expected != 0 ? 1U : 0U)) {
            throw std::runtime_error(name + order.name);
        }
    }
}

int main() {
    for (auto order : orders) {
        order.run(nullptr, nullptr, nullptr, 0, 3, 4);
        order.run(nullptr, nullptr, nullptr, 3, 0, 4);
        Vector C(6, 7);
        order.run(nullptr, nullptr, C.data(), 2, 3, 0);
        if (compare_outputs(C, Vector(6)).bitwise_matches != 6) {
            return 1;
        }
        float a = 1, b = 2, c = 7;
        for (int missing = 0; missing < 4; ++missing) {
            try {
                order.run(missing == 0 ? nullptr : &a, missing == 1 ? nullptr : &b,
                          missing >= 2 ? nullptr : &c, 1, 1, missing == 3 ? 0 : 1);
                return 1;
            } catch (const std::invalid_argument&) {
                if (c != 7) {
                    return 1;
                }
            }
        }
    }
    std::cout << "case,m,n,k,order,bitwise_matches,max_abs,max_rel,max_ulp,failures,first,reference\n";
    auto random_case = [](size_t m, size_t n, size_t k) {
        Vector A(m * k), B(k * n);
        initialize(A, B);
        check("random", A, B, m, n, k);
    };
    for (auto s : {1, 2, 3, 4, 7, 8, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 255, 256, 257}) {
        random_case(s, s, s);
    }
    random_case(1, 256, 4096);
    random_case(4, 256, 4096);
    random_case(4096, 256, 4);
    random_case(3, 17, 29);
    random_case(17, 3, 29);
    random_case(17, 29, 3);
    run_cancellation_cases(check);
}
