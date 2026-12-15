set(SOURCE_SHADER "shapecorners_qt${QT_MAJOR_VERSION}.frag")
set(SOURCE_SHADER_CORE "shapecorners_qt${QT_MAJOR_VERSION}_core.frag")

set(SED_VARIABLES_COMMAND sed -i -e "/#include \"variables.glsl\"/ { r ${CMAKE_SOURCE_DIR}/src/shaders/variables.glsl" -e "d" -e "}")
set(SED_SHADOWS_COMMAND sed -i -e "/#include \"shapecorners_shadows.glsl\"/ { r ${CMAKE_SOURCE_DIR}/src/shaders/shapecorners_shadows.glsl" -e "d" -e "}")
set(SED_SQUIRCLES_COMMAND sed -i -e "/#include \"squircles.glsl\"/ { r ${CMAKE_SOURCE_DIR}/src/shaders/squircles.glsl" -e "d" -e "}")
set(SED_EFFECTS_COMMAND sed -i -e "/#include \"effects.glsl\"/ { r ${CMAKE_SOURCE_DIR}/src/shaders/effects.glsl" -e "d" -e "}")
set(SED_MERGE_GLSL_COMMAND sed -e "/#include \"shapecorners.glsl\"/ { r ${CMAKE_SOURCE_DIR}/src/shaders/shapecorners.glsl" -e "d" -e "}")

add_custom_command(
    OUTPUT
        "${CMAKE_CURRENT_BINARY_DIR}/shapecorners.frag"
        "${CMAKE_CURRENT_BINARY_DIR}/shapecorners_core.frag"
    COMMAND ${SED_MERGE_GLSL_COMMAND} "${CMAKE_CURRENT_SOURCE_DIR}/${SOURCE_SHADER}" > "${CMAKE_CURRENT_BINARY_DIR}/shapecorners.frag"
    COMMAND ${SED_MERGE_GLSL_COMMAND} "${CMAKE_CURRENT_SOURCE_DIR}/${SOURCE_SHADER_CORE}" > "${CMAKE_CURRENT_BINARY_DIR}/shapecorners_core.frag"
    COMMAND ${SED_SHADOWS_COMMAND} "${CMAKE_CURRENT_BINARY_DIR}/shapecorners.frag"
    COMMAND ${SED_EFFECTS_COMMAND} "${CMAKE_CURRENT_BINARY_DIR}/shapecorners.frag"
    COMMAND ${SED_SHADOWS_COMMAND} "${CMAKE_CURRENT_BINARY_DIR}/shapecorners_core.frag"
    COMMAND ${SED_EFFECTS_COMMAND} "${CMAKE_CURRENT_BINARY_DIR}/shapecorners_core.frag"
    COMMAND ${SED_VARIABLES_COMMAND} "${CMAKE_CURRENT_BINARY_DIR}/shapecorners.frag"
    COMMAND ${SED_VARIABLES_COMMAND} "${CMAKE_CURRENT_BINARY_DIR}/shapecorners_core.frag"
    COMMAND ${SED_SQUIRCLES_COMMAND} "${CMAKE_CURRENT_BINARY_DIR}/shapecorners.frag"
    COMMAND ${SED_SQUIRCLES_COMMAND} "${CMAKE_CURRENT_BINARY_DIR}/shapecorners_core.frag"
    DEPENDS
        "${CMAKE_CURRENT_SOURCE_DIR}/${SOURCE_SHADER}"
        "${CMAKE_CURRENT_SOURCE_DIR}/${SOURCE_SHADER_CORE}"
        "${CMAKE_CURRENT_SOURCE_DIR}/shapecorners.glsl"
        "${CMAKE_CURRENT_SOURCE_DIR}/shapecorners_shadows.glsl"
        "${CMAKE_CURRENT_SOURCE_DIR}/effects.glsl"
        "${CMAKE_CURRENT_SOURCE_DIR}/squircles.glsl"
        "${CMAKE_CURRENT_SOURCE_DIR}/variables.glsl"
    VERBATIM
    COMMENT "Merging shapecorners.glsl: shapecorners.frag and shapecorners_core.frag"
)

add_custom_target(
    shaders ALL
    DEPENDS
        "${CMAKE_CURRENT_BINARY_DIR}/shapecorners.frag"
        "${CMAKE_CURRENT_BINARY_DIR}/shapecorners_core.frag"
    SOURCES
        "${CMAKE_CURRENT_SOURCE_DIR}/${SOURCE_SHADER}"
        "${CMAKE_CURRENT_SOURCE_DIR}/${SOURCE_SHADER_CORE}"
)

install(
    FILES
        "${CMAKE_CURRENT_BINARY_DIR}/shapecorners.frag"
        "${CMAKE_CURRENT_BINARY_DIR}/shapecorners_core.frag"
    DESTINATION "${KDE_INSTALL_DATADIR}/kwin/shaders"
)
