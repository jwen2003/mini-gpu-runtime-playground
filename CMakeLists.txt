cmake_minimum_required(VERSION 3.20)

project(
    mini_gpu_runtime_playground
    VERSION 0.1.0
    LANGUAGES CXX
)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

option(
    MINI_GPU_BUILD_FAST_MATH_EXPERIMENT
    "Build the native fast-math kernel and numerical comparison tool"
    OFF
)

add_library(matmul_cpu
    src/cpu/reference.cpp
    src/cpu/ijk.cpp
    src/cpu/ikj.cpp
    src/cpu/loop_orders.cpp
    src/cpu/matmul_dispatch.cpp
    src/cpu/blocked_ikj.cpp
    src/cpu/transposed_b.cpp
    src/runtime/executor.cpp
)

target_include_directories(matmul_cpu
    PUBLIC
        ${PROJECT_SOURCE_DIR}/include
)

target_compile_options(matmul_cpu
    PRIVATE
        -Wall
        -Wextra
        -Wpedantic
)

if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
    target_compile_options(matmul_cpu PRIVATE -fno-fast-math -ffp-contract=off)
endif()

add_executable(correctness_test
    tests/correctness_test.cpp
)

target_link_libraries(correctness_test
    PRIVATE
        matmul_cpu
)

target_compile_options(correctness_test
    PRIVATE
        -Wall
        -Wextra
        -Wpedantic
)

add_executable(cpu_benchmark
    benchmarks/cpu_benchmark.cpp
)

target_link_libraries(cpu_benchmark
    PRIVATE
        matmul_cpu
)

target_compile_options(cpu_benchmark
    PRIVATE
        -Wall
        -Wextra
        -Wpedantic
)

add_executable(executor_benchmark benchmarks/executor_benchmark.cpp)
target_link_libraries(executor_benchmark PRIVATE matmul_cpu)
target_include_directories(executor_benchmark PRIVATE tests)
target_compile_options(executor_benchmark PRIVATE -Wall -Wextra -Wpedantic)

add_executable(systolic_sync_cpu_benchmark benchmarks/systolic_sync_cpu_benchmark.cpp)
target_link_libraries(systolic_sync_cpu_benchmark PRIVATE matmul_cpu)
target_compile_options(systolic_sync_cpu_benchmark PRIVATE -Wall -Wextra -Wpedantic)

if(MINI_GPU_BUILD_FAST_MATH_EXPERIMENT)
    if(NOT CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
        message(FATAL_ERROR
            "The fast-math experiment currently requires GCC or Clang"
        )
    endif()

    add_library(matmul_fast_math STATIC
        src/cpu/transposed_b_fast.cpp
    )

    target_include_directories(matmul_fast_math
        PUBLIC
            ${PROJECT_SOURCE_DIR}/include
    )

    target_compile_options(matmul_fast_math
        PRIVATE
            -Wall
            -Wextra
            -Wpedantic
            -O3
            -march=native
            -ffast-math
    )

    add_executable(numerics_test
        tests/numerics_test.cpp
    )

    target_link_libraries(numerics_test
        PRIVATE
            matmul_cpu
            matmul_fast_math
    )

    target_compile_options(numerics_test
        PRIVATE
            -Wall
            -Wextra
            -Wpedantic
    )
endif()

enable_testing()

add_executable(loop_order_test tests/loop_order_test.cpp)
add_executable(loop_order_benchmark benchmarks/loop_order_benchmark.cpp)
foreach(target loop_order_test loop_order_benchmark)
    target_link_libraries(${target} PRIVATE matmul_cpu)
    target_include_directories(${target} PRIVATE tests)
    target_compile_options(${target} PRIVATE -Wall -Wextra -Wpedantic)
    if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
        target_compile_options(${target} PRIVATE -fno-fast-math -ffp-contract=off)
    endif()
endforeach()
add_test(NAME loop_order_correctness COMMAND loop_order_test)

add_test(
    NAME matmul_correctness
    COMMAND correctness_test
)

add_executable(matmul_dispatch_test tests/matmul_dispatch_test.cpp)
target_link_libraries(matmul_dispatch_test PRIVATE matmul_cpu)
target_include_directories(matmul_dispatch_test PRIVATE src/cpu)
target_compile_options(matmul_dispatch_test PRIVATE -Wall -Wextra -Wpedantic)
add_test(NAME matmul_dispatch COMMAND matmul_dispatch_test)

add_executable(executor_test tests/executor_test.cpp)
target_link_libraries(executor_test PRIVATE matmul_cpu)
target_compile_options(executor_test PRIVATE -Wall -Wextra -Wpedantic)
add_test(NAME synchronous_executor COMMAND executor_test)

add_executable(blocked_numerics_test tests/blocked_numerics_test.cpp)
target_link_libraries(blocked_numerics_test PRIVATE matmul_cpu)
target_compile_options(blocked_numerics_test PRIVATE -Wall -Wextra -Wpedantic)
add_test(NAME blocked_numerics COMMAND blocked_numerics_test)

option(MINI_GPU_BUILD_REGISTER_EXPERIMENT "Build the register blocking comparison" OFF)

option(MINI_GPU_BUILD_MICROTILE_SEARCH "Build the strict SSE microtile search" OFF)

option(MINI_GPU_BUILD_DISPATCH_SSE "Build the strict SSE candidate for Matmul dispatch" OFF)

set(matmul_profile_flags
    "${CMAKE_CXX_FLAGS}|${CMAKE_CXX_COMPILER_TARGET}|shared=${BUILD_SHARED_LIBS}|ipo=${CMAKE_INTERPROCEDURAL_OPTIMIZATION}|sse=${MINI_GPU_BUILD_DISPATCH_SSE}"
)
set(matmul_configs ${CMAKE_CONFIGURATION_TYPES} ${CMAKE_BUILD_TYPE})
list(REMOVE_DUPLICATES matmul_configs)
foreach(config IN LISTS matmul_configs)
    string(TOUPPER "${config}" config_upper)
    string(APPEND matmul_profile_flags "|${config}:${CMAKE_CXX_FLAGS_${config_upper}}")
endforeach()
string(SHA256 matmul_flags_id "${matmul_profile_flags}")
target_compile_definitions(matmul_cpu PRIVATE
    MINI_GPU_MATMUL_PLATFORM="${CMAKE_SYSTEM_NAME}-${CMAKE_SYSTEM_PROCESSOR}"
    MINI_GPU_MATMUL_BUILD="${CMAKE_CXX_COMPILER_ID}-${CMAKE_CXX_COMPILER_VERSION}-$<CONFIG>-${matmul_flags_id}"
)

if(MINI_GPU_BUILD_REGISTER_EXPERIMENT OR MINI_GPU_BUILD_MICROTILE_SEARCH
   OR MINI_GPU_BUILD_DISPATCH_SSE)
    # SSE is baseline on x86-64, including systems without AVX or FMA.
    if(NOT CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|AMD64|amd64)$"
       OR NOT CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
        message(FATAL_ERROR "Strict SSE builds require x86-64 and GCC/Clang")
    endif()

    add_library(matmul_register_strict STATIC src/cpu/register_blocked_ikj.cpp)
    target_include_directories(matmul_register_strict PRIVATE include)
    target_compile_options(matmul_register_strict PRIVATE
        -Wall -Wextra -Wpedantic -fno-fast-math -ffp-contract=off
    )
endif()

if(MINI_GPU_BUILD_DISPATCH_SSE)
    if(BUILD_SHARED_LIBS)
        set_target_properties(matmul_register_strict PROPERTIES POSITION_INDEPENDENT_CODE ON)
    endif()
    target_link_libraries(matmul_cpu PRIVATE matmul_register_strict)
    target_compile_definitions(matmul_cpu PRIVATE MINI_GPU_DISPATCH_HAS_SSE)
    target_compile_definitions(matmul_dispatch_test PRIVATE MINI_GPU_EXPECT_DISPATCH_SSE)

    add_executable(dispatch_benchmark benchmarks/dispatch_benchmark.cpp)
    target_link_libraries(dispatch_benchmark PRIVATE matmul_cpu)
    target_include_directories(dispatch_benchmark PRIVATE src/cpu tests)
    target_compile_options(dispatch_benchmark PRIVATE
        -Wall -Wextra -Wpedantic -fno-fast-math -ffp-contract=off
    )
endif()

if(MINI_GPU_BUILD_REGISTER_EXPERIMENT)
    add_library(matmul_register_fast STATIC
        src/cpu/ikj.cpp
        src/cpu/blocked_ikj.cpp
        src/cpu/register_blocked_ikj.cpp
    )
    target_include_directories(matmul_register_fast PRIVATE include)
    target_compile_options(matmul_register_fast PRIVATE -Wall -Wextra -Wpedantic)
    # Compile exactly the same implementations under another numerical policy.
    # Renaming the symbols lets the strict harness link both variants.
    target_compile_definitions(matmul_register_fast PRIVATE
        matmul_cpu_ikj=matmul_cpu_ikj_fast
        matmul_cpu_blocked_ikj=matmul_cpu_blocked_ikj_fast
        matmul_cpu_register_blocked_ikj=matmul_cpu_register_blocked_ikj_fast
    )
    target_compile_options(matmul_register_fast PRIVATE -ffast-math)

    add_executable(register_experiment benchmarks/register_experiment.cpp)
    target_link_libraries(register_experiment PRIVATE
        matmul_cpu matmul_register_strict matmul_register_fast
    )
    target_include_directories(register_experiment PRIVATE tests)
    target_compile_options(register_experiment PRIVATE -Wall -Wextra -Wpedantic)
    add_test(NAME register_numerics COMMAND register_experiment numerics)
endif()

if(MINI_GPU_BUILD_MICROTILE_SEARCH)
    add_executable(microtile_search benchmarks/register_experiment.cpp)
    target_link_libraries(microtile_search PRIVATE matmul_cpu matmul_register_strict)
    target_include_directories(microtile_search PRIVATE tests)
    target_compile_definitions(microtile_search PRIVATE MINI_GPU_MICROTILE_SEARCH)
    target_compile_options(microtile_search PRIVATE -Wall -Wextra -Wpedantic)
    add_test(NAME microtile_numerics COMMAND microtile_search numerics)
endif()
