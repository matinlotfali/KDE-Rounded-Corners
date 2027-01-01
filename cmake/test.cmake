add_test (NAME KWinEffectSupport COMMAND sh ${CMAKE_CURRENT_SOURCE_DIR}/tools/isSupported.sh)
set_property (TEST KWinEffectSupport PROPERTY PASS_REGULAR_EXPRESSION "true")

if(BUILD_TESTING)
    add_executable(shadow_rules_test tests/ShadowRules.cpp)
    target_link_libraries(shadow_rules_test PRIVATE KF6::KCMUtils KF6::CoreAddons Qt6::Widgets)
    add_dependencies(shadow_rules_test kwin_shapecorners_config)
    add_test(NAME ShadowRules COMMAND shadow_rules_test $<TARGET_FILE:kwin_shapecorners_config>)
endif()
