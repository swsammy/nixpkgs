{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  python3,
  zlib,
  libssh2,
  openssl,
  pcre2,
  libiconv,
  staticBuild ? stdenv.hostPlatform.isStatic,
  llhttp,
  withGssapi ? false,
  krb5,
  # for passthru.tests
  nixVersions,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "libgit2";
  version = "2.0.0";

  strictDeps = true;
  __structuredAttrs = true;

  outputs = [
    "lib"
    "dev"
    "out"
  ];

  src = fetchFromGitHub {
    owner = "libgit2";
    repo = "libgit2";
    tag = "v${finalAttrs.version}";
    hash = "sha256-LnQBAxITKT6aJsRVVaO1e1MOrKoTuOkFcl605bcCWoc=";
  };

  cmakeFlags = [
    "-DUSE_REGEX=pcre2"
    "-DUSE_HTTP_PARSER=llhttp"
    "-DUSE_SSH=ON"
    "-DUSE_COMPRESSION=zlib"
    (lib.cmakeBool "USE_AUTH_NEGOTIATE" withGssapi)
    (lib.cmakeBool "BUILD_SHARED_LIBS" (!staticBuild))
  ]
  ++ lib.optionals stdenv.hostPlatform.isWindows [
    "-DDLLTOOL=${stdenv.cc.bintools.targetPrefix}dlltool"
    # For ws2_32, referred to by a `*.pc` file
    "-DCMAKE_LIBRARY_PATH=${stdenv.cc.libc}/lib"
  ]
  ++ lib.optionals stdenv.hostPlatform.isOpenBSD [
    # openbsd headers fail with default c90
    "-DCMAKE_C_STANDARD=99"
  ];

  nativeBuildInputs = [
    cmake
    python3
    pkg-config
  ];

  buildInputs = [
    zlib
    libssh2
    openssl
    pcre2
    llhttp
  ]
  ++ lib.optional withGssapi krb5;

  propagatedBuildInputs = lib.optional (!stdenv.hostPlatform.isLinux) libiconv;

  doCheck = true;
  checkPhase = ''
    testArgs=(-v -xonline)

    # slow
    testArgs+=(-xclone::nonetwork::bad_urls)

    # failed to set permissions on ...: Operation not permitted
    testArgs+=(-xrepo::init::extended_1)
    testArgs+=(-xrepo::template::extended_with_template_and_shared_mode)

    (
      set -x
      ./libgit2_tests ''${testArgs[@]}
    )
  '';

  passthru.tests =
    let
      components = nixVersions.nixComponents_git.overrideScope (
        _: _: {
          libgit2 = finalAttrs.finalPackage;
        }
      );
    in
    {
      nix-fetchers = components.nix-fetchers-tests.tests.run;
    }
    //
      lib.optionalAttrs
        (
          stdenv.hostPlatform.isUnix
          && !stdenv.hostPlatform.isStatic
          && stdenv.buildPlatform.canExecute stdenv.hostPlatform
        )
        {
          nix-functional = components.nix-functional-tests;
        };

  meta = {
    changelog = "https://github.com/libgit2/libgit2/releases/tag/${finalAttrs.src.tag}";
    description = "Linkable library implementation of Git that you can use in your application";
    mainProgram = "git2";
    homepage = "https://libgit2.org/";
    license = with lib.licenses; WITH gpl2Only gccException20;
    platforms = lib.platforms.all;
    maintainers = [ ];
  };
})
