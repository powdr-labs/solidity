set(libsolcli_sources
	CommandLineInterface.cpp CommandLineInterface.h
	CommandLineParser.cpp CommandLineParser.h
	Exceptions.h
)

add_library(solcli ${libsolcli_sources})
target_link_libraries(solcli PUBLIC solidity Boost::boost Boost::program_options)

if (USE_YULC)
	# PRIVATE: yulc.h is an implementation detail of CommandLineInterface.cpp and
	# nothing outside solcli refers to it. The archive itself still propagates to
	# the solc link, as it must -- it may only be linked into an executable.
	target_link_libraries(solcli PRIVATE Yulc::yulc)
	target_compile_definitions(solcli PRIVATE SOLC_HAVE_YULC)
endif()

set(sources main.cpp)

add_executable(solc ${sources})
target_link_libraries(solc PRIVATE solcli)

include(GNUInstallDirs)
install(TARGETS solc DESTINATION "${CMAKE_INSTALL_BINDIR}")

if(SOLC_LINK_STATIC AND UNIX AND NOT APPLE)
	# Produce solc as statically linked binary (includes C/C++ standard libraries)
	# This is not supported on macOS, see
	# https://developer.apple.com/library/content/qa/qa1118/_index.html.
	set_target_properties(
		solc PROPERTIES
		LINK_FLAGS -static
		LINK_SEARCH_START_STATIC ON
		LINK_SEARCH_END_STATIC ON
	)
elseif(SOLC_STATIC_STDLIBS AND UNIX AND NOT APPLE)
	set_target_properties(
		solc PROPERTIES
		LINK_FLAGS "-static-libgcc -static-libstdc++"
	)
endif()

if(SOLC_STRIP_SYMBOLS AND UNIX AND NOT APPLE)
	# Tell the linker to omit .symtab/.strtab. Note that this discards the debug
	# info of a RelWithDebInfo build along with them, which is why it is opt-in
	# even though the default build type is not Release.
	#
	# target_link_options() rather than the LINK_FLAGS property above, because
	# this has to compose with whatever SOLC_LINK_STATIC or SOLC_STATIC_STDLIBS
	# already put there.
	target_link_options(solc PRIVATE "LINKER:-s")
endif()
