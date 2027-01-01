cmake_minimum_required(VERSION 3.21)

# The Windows app and the KDE widget use the same event format and release version.
file(READ "${CMAKE_CURRENT_SOURCE_DIR}/../metadata.json" METADATA)
string(JSON DEADLINES_VERSION GET "${METADATA}" KPlugin Version)
project(Deadlines VERSION "${DEADLINES_VERSION}" LANGUAGES CXX)

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Widgets Network Sql)
qt_standard_project_setup(REQUIRES 6.8)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(SHARED_UI "${CMAKE_CURRENT_SOURCE_DIR}/../contents/ui")
set(QML_STAGE "${CMAKE_CURRENT_BINARY_DIR}/qml")
file(MAKE_DIRECTORY "${QML_STAGE}")

# Copy the portable QML only. KDE's main.qml is deliberately excluded.
set(SHARED_NAMES Dashboard.qml DeadlineStore.qml EventEditor.qml TagManager.qml PersistentStore.qml SqlStorage.qml Logic.js)
set(QML_FILES "")
foreach(name IN LISTS SHARED_NAMES)
    configure_file("${SHARED_UI}/${name}" "${QML_STAGE}/${name}" COPYONLY)
    list(APPEND QML_FILES "${QML_STAGE}/${name}")
endforeach()
foreach(name DesktopWindow.qml DesktopSmoke.qml app.png)
    configure_file("${CMAKE_CURRENT_SOURCE_DIR}/${name}" "${QML_STAGE}/${name}" COPYONLY)
    list(APPEND QML_FILES "${QML_STAGE}/${name}")
endforeach()

qt_add_executable(Deadlines WIN32 main.cpp)
if(WIN32)
    enable_language(RC)
    configure_file(app.rc.in "${CMAKE_CURRENT_BINARY_DIR}/app.rc" @ONLY)
    target_sources(Deadlines PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/app.rc")
    target_link_libraries(Deadlines PRIVATE shell32)
endif()

target_compile_definitions(Deadlines PRIVATE DEADLINES_VERSION="${PROJECT_VERSION}")
target_link_libraries(Deadlines PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets Qt6::Network Qt6::Sql)

# The app loads QML and artwork directly from its embedded resources.
qt_add_resources(Deadlines "desktop_ui"
    PREFIX "/deadlines"
    BASE "${QML_STAGE}"
    FILES ${QML_FILES}
)
