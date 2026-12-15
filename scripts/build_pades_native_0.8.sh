#!/bin/bash
# Helper di verifica per la cofirma (.p7m): signum-pades-local dal Signum fissato,
# con FreeType 2.13.3 (statica) e PoDoFo 1.1.2 (condivisa) dai sorgenti in
# Signum/Resources/ThirdPartySources. OpenSSL e libxml2 vengono dal prefisso
# nativo di HalleyMac. Niente Homebrew nei link (cmake serve solo a compilare).
#
#   bash scripts/build_pades_native_0.8.sh SIGNUM_SOURCE NATIVE_PREFIX OUTPUT [ARCHS]
#
# ARCHS: "arm64;x86_64" (predefinito, universale) oppure una sola architettura.
# Il prefisso nativo deve contenere le stesse architetture (vedi
# merge_universal_prefix_0.8.py). OUTPUT deve essere una cartella nuova.
# Risultato: OUTPUT/pades/signum-pades-local e il prefisso OUTPUT/prefix
# (da passare a build_signum_0.8.py come --verification-helper/--verification-prefix).
set -euo pipefail
SIGNUM="$(cd "${1:?SIGNUM_SOURCE}" && pwd)"
HPFX="$(cd "${2:?NATIVE_PREFIX}" && pwd)"
OUT="${3:?OUTPUT}"
ARCHS="${4:-arm64;x86_64}"
CMAKE="${CMAKE:-$(command -v cmake || echo /opt/homebrew/bin/cmake)}"
[[ -e "$OUT" ]] && { echo "ERRORE: $OUT esiste già" >&2; exit 1; }
[[ "$(git -C "$SIGNUM" rev-parse HEAD)" == 09316e046a4dd101ce74410a6eeccee6911d4783 ]] || { echo "ERRORE: Signum non al commit fissato" >&2; exit 1; }
mkdir -p "$OUT/sources"; OUT="$(cd "$OUT" && pwd)"
PFX=$OUT/prefix
tar -xf "$SIGNUM/Resources/ThirdPartySources/freetype.tar.xz" -C "$OUT/sources"
tar -xzf "$SIGNUM/Resources/ThirdPartySources/podofo.tar.gz" -C "$OUT/sources"
SDK=$(/usr/bin/xcrun --sdk macosx --show-sdk-path)
export PATH=/usr/bin:/bin:/usr/sbin:/sbin SDKROOT=$SDK MACOSX_DEPLOYMENT_TARGET=13.0 PKG_CONFIG_LIBDIR=/nonexistent LC_ALL=C
unset CFLAGS CXXFLAGS LDFLAGS CPATH LIBRARY_PATH
COMMON=(-DCMAKE_BUILD_TYPE=Release "-DCMAKE_INSTALL_PREFIX=$PFX" "-DCMAKE_PREFIX_PATH=$PFX;$HPFX"
  -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 "-DCMAKE_OSX_ARCHITECTURES=$ARCHS" "-DCMAKE_OSX_SYSROOT=$SDK"
  "-DCMAKE_IGNORE_PREFIX_PATH=/opt/homebrew;/usr/local" -DCMAKE_FIND_USE_PACKAGE_REGISTRY=OFF
  -DCMAKE_FIND_USE_SYSTEM_PACKAGE_REGISTRY=OFF -DCMAKE_DISABLE_FIND_PACKAGE_PkgConfig=TRUE
  "-DCMAKE_C_FLAGS=-ffile-prefix-map=$OUT=." "-DCMAKE_CXX_FLAGS=-ffile-prefix-map=$OUT=.")
lib() { "$CMAKE" -S "$OUT/sources/$1" -B "$OUT/$1-build" "${COMMON[@]}" "${@:2}"
        "$CMAKE" --build "$OUT/$1-build" --parallel 8; "$CMAKE" --install "$OUT/$1-build"; }
lib freetype-2.13.3 -DBUILD_SHARED_LIBS=OFF -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_PNG=ON -DFT_DISABLE_ZLIB=ON
lib podofo-1.1.2 -DPODOFO_BUILD_LIB_ONLY=ON -DPODOFO_BUILD_STATIC=OFF -DPODOFO_WITH_FONTMANAGER=OFF -DPODOFO_WITH_AFDKO=OFF \
  "-DOPENSSL_ROOT_DIR=$HPFX" -DOPENSSL_USE_STATIC_LIBS=FALSE \
  "-DFREETYPE_LIBRARY_RELEASE=$PFX/lib/libfreetype.a" "-DFREETYPE_INCLUDE_DIRS=$PFX/include/freetype2" \
  -DCMAKE_DISABLE_FIND_PACKAGE_JPEG=TRUE -DCMAKE_DISABLE_FIND_PACKAGE_PNG=TRUE -DCMAKE_DISABLE_FIND_PACKAGE_TIFF=TRUE \
  -DCMAKE_DISABLE_FIND_PACKAGE_LCMS2=TRUE -DCMAKE_DISABLE_FIND_PACKAGE_Doxygen=TRUE \
  "-DLIBXML2_INCLUDE_DIR=$HPFX/include/libxml2" "-DLIBXML2_LIBRARY=$HPFX/lib/libxml2.dylib"
"$CMAKE" -S "$SIGNUM/Tools/PAdESPrototype" -B "$OUT/pades" "${COMMON[@]}" "-DOPENSSL_ROOT_DIR=$HPFX" \
  -DOPENSSL_USE_STATIC_LIBS=FALSE -DSIGNUM_BUILD_OFFLINE_TESTS=ON \
  "-DCMAKE_C_FLAGS=-ffile-prefix-map=$SIGNUM=." "-DCMAKE_CXX_FLAGS=-ffile-prefix-map=$SIGNUM=."
"$CMAKE" --build "$OUT/pades" --parallel 8
EXPECTED="$(echo "$ARCHS" | tr ';' '\n' | sort | xargs)"
for BIN in "$OUT/pades/signum-pades-local" "$PFX/lib/libpodofo.4.dylib"; do
  GOT="$(/usr/bin/lipo -archs "$BIN" | tr ' ' '\n' | sort | xargs)"
  [[ "$GOT" == "$EXPECTED" ]] || { echo "ERRORE: $BIN ha «$GOT», attese «$EXPECTED»" >&2; exit 1; }
done
echo "OK: signum-pades-local ($EXPECTED) in $OUT/pades"
