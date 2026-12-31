# Android arm64: a second build of ggml-cpu for the processors that have the dot product instructions (most since 2018), chosen
# when the library loads (ggml-backend-reg.cpp, see patches/llama.cpp.patch). The first one stays armv8-a, for the older ones.
#
# Both define the same symbols, so the second is merged into one object whose only global symbol is its registration function. Its
# COMDAT groups must go too: else the linker could keep the inline functions of one build for both, and an old phone would crash.
function(add_cpu_dotprod)
    get_target_property(sources ggml-cpu SOURCES)
    get_target_property(source_dir ggml-cpu SOURCE_DIR)
    list(FILTER sources EXCLUDE REGEX "\\.h$")
    list(TRANSFORM sources PREPEND "${source_dir}/" REGEX "^[^/:]+/")

    add_library(ggml-cpu-dotprod-objects OBJECT ${sources})
    target_compile_features(ggml-cpu-dotprod-objects PRIVATE c_std_11 cxx_std_17)
    target_include_directories(ggml-cpu-dotprod-objects PRIVATE $<TARGET_PROPERTY:ggml-cpu,INCLUDE_DIRECTORIES>)
    target_compile_definitions(ggml-cpu-dotprod-objects PRIVATE $<TARGET_PROPERTY:ggml-cpu,COMPILE_DEFINITIONS>)
    target_compile_options(ggml-cpu-dotprod-objects PRIVATE -march=armv8.2-a+dotprod+fp16 -Wno-return-type)
    set_target_properties(ggml-cpu-dotprod-objects PROPERTIES POSITION_INDEPENDENT_CODE ON)

    set(merged ${CMAKE_CURRENT_BINARY_DIR}/ggml-cpu-dotprod-merged.o)
    set(object ${CMAKE_CURRENT_BINARY_DIR}/ggml-cpu-dotprod.o)
    add_custom_command(
        OUTPUT ${object}
        COMMAND ${CMAKE_CXX_COMPILER} --target=${CMAKE_CXX_COMPILER_TARGET} -nostdlib -r -o ${merged} $<TARGET_OBJECTS:ggml-cpu-dotprod-objects>
        COMMAND ${CMAKE_OBJCOPY} --remove-section=.group --keep-global-symbol=ggml_backend_cpu_reg
                --redefine-sym=ggml_backend_cpu_reg=ggml_backend_cpu_reg_dotprod ${merged} ${object}
        DEPENDS ggml-cpu-dotprod-objects $<TARGET_OBJECTS:ggml-cpu-dotprod-objects>
        COMMAND_EXPAND_LISTS VERBATIM
    )
    set_source_files_properties(${object} PROPERTIES EXTERNAL_OBJECT ON GENERATED ON)
    add_library(ggml-cpu-dotprod STATIC ${object})
    set_target_properties(ggml-cpu-dotprod PROPERTIES LINKER_LANGUAGE CXX)

    target_compile_definitions(ggml PRIVATE GGML_USE_CPU_DOTPROD)
    target_link_libraries(ggml PUBLIC ggml-cpu-dotprod)
endfunction()
