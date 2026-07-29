# Makes the powdr-labs verified Yul -> EVM compiler (libyulc) available as the
# imported target Yulc::yulc.
#
# libyulc is a prebuilt binary release of https://github.com/powdr-labs/yul-compiler:
# a Lean-compiled compiler behind a small C interface (yulc.h). It is not built
# from source here -- that would require the Lean toolchain and a Mathlib build.
# By default the pinned release below is downloaded and cached in the build
# directory; point YULC_ROOT at an extracted release (or at yul-compiler's own
# .lake/build/c) to use a local build instead.
#
# The static archive is used deliberately. It is a merged archive containing the
# whole closure, Lean runtime included, so solc stays a single self-contained
# binary with no runtime library search path to get right. This only works when
# linking an executable: the Lean runtime is compiled with local-exec TLS, which
# no linker accepts inside a shared object. The release also ships libyulc.so
# for that case, but solc does not need it.

set(YULC_VERSION "0.0.1" CACHE STRING "Version of the libyulc release to download")
set(YULC_RELEASE_SHA256
	"1b8bf1c09cb6b3feaef4efe3d10c3c3348d0a96dc3cf17ba818aabe357d0f32f"
	CACHE STRING "SHA-256 of the libyulc release tarball"
)
set(YULC_ROOT "" CACHE PATH
	"Directory containing a prebuilt libyulc (yulc.h and libyulc.a). \
Downloads the pinned release when empty."
)

if (NOT UNIX OR APPLE)
	message(FATAL_ERROR "USE_YULC is only supported on Linux; libyulc is released for x86_64 Linux only.")
endif()

if (SOLC_LINK_STATIC)
	# libyulc.a already brings its own libc++ and glibc-dependent Lean runtime.
	# Folding that into a fully static binary is untested; refuse rather than
	# produce something subtly broken.
	message(FATAL_ERROR "USE_YULC is not supported together with SOLC_LINK_STATIC.")
endif()

if (YULC_ROOT)
	set(_yulc_dir "${YULC_ROOT}")
	message(STATUS "Using libyulc from ${_yulc_dir}")
else()
	# The release workflow derives the tarball name from the tag by stripping only
	# the "libyulc-" prefix, so the "v" stays in it.
	set(_yulc_name "libyulc-v${YULC_VERSION}-x86_64-linux")
	include(FetchContent)
	FetchContent_Declare(
		yulc
		URL "https://github.com/powdr-labs/yul-compiler/releases/download/libyulc-v${YULC_VERSION}/${_yulc_name}.tar.gz"
		URL_HASH "SHA256=${YULC_RELEASE_SHA256}"
		DOWNLOAD_EXTRACT_TIMESTAMP TRUE
	)
	# The tarball has no CMakeLists.txt, so this only downloads and extracts it.
	FetchContent_MakeAvailable(yulc)
	set(_yulc_dir "${yulc_SOURCE_DIR}")
endif()

find_library(YULC_LIBRARY NAMES libyulc.a PATHS "${_yulc_dir}" NO_DEFAULT_PATH REQUIRED
	DOC "Path to the merged libyulc static archive"
)
find_file(YULC_HEADER NAMES yulc.h PATHS "${_yulc_dir}" NO_DEFAULT_PATH REQUIRED
	DOC "Path to the libyulc public header"
)
get_filename_component(_yulc_includedir "${YULC_HEADER}" DIRECTORY)

add_library(Yulc::yulc STATIC IMPORTED GLOBAL)
set_target_properties(Yulc::yulc PROPERTIES
	IMPORTED_LOCATION "${YULC_LIBRARY}"
	INTERFACE_INCLUDE_DIRECTORIES "${_yulc_includedir}"
	# What `leanc --print-ldflags` requires of the runtime baked into the archive.
	INTERFACE_LINK_LIBRARIES "Threads::Threads;${CMAKE_DL_LIBS};rt;m"
)

message(STATUS "Found libyulc: ${YULC_LIBRARY}")
