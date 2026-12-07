VARIANT=$1

case "$VARIANT" in
    intel-v3)  DEF=itzi_oneapi.def; ARCH_FLAGS="-march=x86-64-v3 -fp-model=precise" ;;
    intel-v4)  DEF=itzi_oneapi.def; ARCH_FLAGS="-march=x86-64-v4 -mprefer-vector-width=512 -fp-model=precise" ;;
    intel-clx) DEF=itzi_oneapi.def; ARCH_FLAGS="-xCASCADELAKE -qopt-zmm-usage=high -fp-model=precise" ;;
    intel-spr) DEF=itzi_oneapi.def; ARCH_FLAGS="-xSAPPHIRERAPIDS -qopt-zmm-usage=high -fp-model=precise" ;;
    intel-gnr) DEF=itzi_oneapi.def; ARCH_FLAGS="-xGRANITERAPIDS -qopt-zmm-usage=high -fp-model=precise" ;;
    amd-v3)    DEF=itzi_aocc.def; ARCH_FLAGS="-march=x86-64-v3 -ffp-model=precise" ;;
    amd-v4)    DEF=itzi_aocc.def; ARCH_FLAGS="-march=x86-64-v4 -mprefer-vector-width=512 -ffp-model=precise" ;;
    amd-zen4)  DEF=itzi_aocc.def; ARCH_FLAGS="-march=znver4 -ffp-model=precise" ;;
    amd-zen5)  DEF=itzi_aocc.def; ARCH_FLAGS="-march=znver5 -ffp-model=precise" ;;
    *)         echo "variant.sh: unknown preset '$VARIANT'"; return 1 ;;
esac

IMAGE=itzi_v26.6_$VARIANT.sif
