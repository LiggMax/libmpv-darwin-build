{
  pkgs ? import ../../utils/default/pkgs.nix,
  os ? import ../../utils/default/os.nix,
  arch ? pkgs.callPackage ../../utils/default/arch.nix { }
}:

let
  pname = "libplacebo";
  oses = import ../../utils/constants/oses.nix;
  packages = import ../../../packages.lock.nix;
  packageLock = packages.${pname};
  inherit (packageLock) version;
  callPackage = pkgs.lib.callPackageWith { inherit pkgs os arch; };
  nativeFile = callPackage ../../utils/native-file/default.nix { };
  crossFile = callPackage ../../utils/cross-file/default.nix { };
  fastFloat = callPackage ../../utils/fetch-tarball/default.nix {
    name = "fast-float-source";
    inherit (packages.fast-float) url sha256;
  };
  vulkanHeaders = callPackage ../../utils/fetch-tarball/default.nix {
    name = "vulkan-headers-source";
    inherit (packages.vulkan-headers) url sha256;
  };
  python = pkgs.python3.withPackages (ps: [
    ps.glad2
    ps.jinja2
  ]);
in
pkgs.stdenvNoCC.mkDerivation {
  inherit pname version;
  src = callPackage ../../utils/fetch-tarball/default.nix {
    name = "${pname}-source-${version}";
    inherit (packageLock) url sha256;
  };

  patches = pkgs.lib.optional (os == oses.ios)
    ../../../patches/libplacebo-ios-gl-luminance.patch;

  nativeBuildInputs = [
    pkgs.meson
    pkgs.ninja
    pkgs.pkg-config
    python
  ];

  postPatch = ''
    # The source archive omits upstream submodules. Vulkan stubs still need headers.
    mkdir -p 3rdparty/fast_float 3rdparty/Vulkan-Headers
    cp -R ${fastFloat}/include 3rdparty/fast_float/
    cp -R ${vulkanHeaders}/include ${vulkanHeaders}/registry 3rdparty/Vulkan-Headers/
    substituteInPlace meson.build \
      --replace-fail "find_installation()" "find_installation('${python}/bin/python3')"
  '';

  configurePhase = ''
    runHook preConfigure
    meson setup build \
      --native-file ${nativeFile} \
      --cross-file ${crossFile} \
      --prefix=$out \
      --libdir=lib \
      --wrap-mode=nodownload \
      --auto-features=disabled \
      -Ddefault_library=shared \
      -Ddemos=false \
      -Dopengl=enabled \
      -Dgl-proc-addr=disabled
    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild
    meson compile -C build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    meson install -C build
    runHook postInstall
  '';
}
