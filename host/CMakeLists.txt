cmake_minimum_required(VERSION 3.16)
project(luma_host LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick)
find_package(LayerShellQt REQUIRED)

add_executable(luma-host main.cpp HostBridge.cpp HostBridge.hpp)
target_link_libraries(luma-host PRIVATE
  Qt6::Core
  Qt6::Gui
  Qt6::Qml
  Qt6::Quick
  LayerShellQt::Interface
)
get_filename_component(LUMA_THEMES_INDEX
  "${CMAKE_CURRENT_SOURCE_DIR}/../themes/index.json" ABSOLUTE)

target_compile_definitions(luma-host PRIVATE
  LUMA_QML_MAIN="${CMAKE_CURRENT_SOURCE_DIR}/qml/Main.qml"
  LUMA_THEMES_INDEX="${LUMA_THEMES_INDEX}"
)
