if(NOT DEFINED BRIDGE OR NOT EXISTS "${BRIDGE}")
    message(FATAL_ERROR "fmcore-bridge executable was not supplied")
endif()

execute_process(
    COMMAND "${BRIDGE}" draft-preview 270544960
    RESULT_VARIABLE first_code
    OUTPUT_VARIABLE first_output
    ERROR_VARIABLE first_error
)
if(NOT first_code EQUAL 0)
    message(FATAL_ERROR "first bridge invocation failed (${first_code}): ${first_error}")
endif()

execute_process(
    COMMAND "${BRIDGE}" draft-preview 270544960
    RESULT_VARIABLE second_code
    OUTPUT_VARIABLE second_output
    ERROR_VARIABLE second_error
)
if(NOT second_code EQUAL 0)
    message(FATAL_ERROR "second bridge invocation failed (${second_code}): ${second_error}")
endif()

if(NOT first_output STREQUAL second_output)
    message(FATAL_ERROR "the same content and seed produced different bridge bytes")
endif()

string(JSON response_schema ERROR_VARIABLE json_error GET "${first_output}" schema)
if(json_error OR NOT response_schema STREQUAL "fmcore.bridge.v1")
    message(FATAL_ERROR "bridge output is not the expected fmcore.bridge.v1 JSON object")
endif()
