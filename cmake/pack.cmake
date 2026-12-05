# these are cache variables, so they could be overwritten with -D,
set(CPACK_PACKAGE_NAME ${CMAKE_PACKAGE_NAME} CACHE STRING ${CMAKE_PACKAGE_NAME})
set(CPACK_PACKAGING_INSTALL_PREFIX "/usr")
set(CPACK_PACKAGE_FILE_NAME "${CMAKE_PACKAGE_NAME}")
set(CPACK_PACKAGE_VERSION "${CMAKE_PROJECT_VERSION}")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "Rounds the corners of your windows in KDE Plasma 6")
set(CPACK_PACKAGE_CONTACT "matinlotfali@gmail.com")

set(CPACK_RPM_PACKAGE_NAME "${CMAKE_PACKAGE_NAME}")
set(CPACK_RPM_PACKAGE_LICENSE "GPL-3.0")

set(CPACK_DEBIAN_PACKAGE_MAINTAINER "Matin Lotfaliei")
set(CPACK_DEBIAN_PACKAGE_SECTION "kde")

# autogenerate dependency information
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)

# The effect loads only in the KWin version it was built against, so each package requires that version.
get_target_property(KWIN_LIB_FILE ${KWIN_LIB_NAME}::kwin LOCATION)
execute_process(COMMAND rpm -qf --qf "%{NAME} = %{VERSION}" ${KWIN_LIB_FILE}
        OUTPUT_VARIABLE KWIN_RPM_REQUIRES RESULT_VARIABLE KWIN_RPM_RESULT ERROR_QUIET)
if (KWIN_RPM_RESULT EQUAL 0)
    set(CPACK_RPM_PACKAGE_REQUIRES "${KWIN_RPM_REQUIRES}")
endif ()
execute_process(COMMAND dpkg-query -S ${KWIN_LIB_FILE}
        OUTPUT_VARIABLE KWIN_DEB_OWNER RESULT_VARIABLE KWIN_DEB_RESULT ERROR_QUIET)
if (KWIN_DEB_RESULT EQUAL 0)
    string(REGEX REPLACE "[:,].*" "" KWIN_DEB_PACKAGE "${KWIN_DEB_OWNER}")
    execute_process(COMMAND dpkg-query -W -f=\${Version} ${KWIN_DEB_PACKAGE} OUTPUT_VARIABLE KWIN_DEB_VERSION)
    # Every Debian revision of this upstream version sorts below the version with "+" appended.
    string(REGEX REPLACE "-[^-]*$" "" KWIN_DEB_VERSION "${KWIN_DEB_VERSION}")
    set(CPACK_DEBIAN_PACKAGE_DEPENDS "${KWIN_DEB_PACKAGE} (>= ${KWIN_DEB_VERSION}), ${KWIN_DEB_PACKAGE} (<< ${KWIN_DEB_VERSION}+)")
endif ()
message(STATUS "KWin pin: rpm '${CPACK_RPM_PACKAGE_REQUIRES}', deb '${CPACK_DEBIAN_PACKAGE_DEPENDS}'")

include(CPack)
# To generate deb files, install 'dpkg-dev' package and then run 'cpack -G DEB'
