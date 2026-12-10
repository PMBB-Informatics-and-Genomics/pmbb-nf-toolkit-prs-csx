// Assemble a PRS-CSx --ref_dir from staged files: ldblk_<panel>_<pop>.tar.gz archives are
// unpacked, other files (snpinfo_mult_<panel>_hm3) and directories are copied in.
process PREPARE_LD_REF {
    label 'process_single'

    input:
    path(ld_files, stageAs: 'inputs/*')

    output:
    path('ld_ref'), emit: ld_ref

    script:
    """
    mkdir ld_ref
    for f in inputs/*; do
        case "\$f" in
            *.tar.gz|*.tgz) tar -xzf "\$f" -C ld_ref ;;
            *) cp -rL "\$f" ld_ref/ ;;
        esac
    done
    ls ld_ref | grep -q '^snpinfo_mult_' \
        || { echo "ld_ref_files must include snpinfo_mult_1kg_hm3 or snpinfo_mult_ukbb_hm3" >&2; exit 1; }
    ls -l ld_ref
    """

    stub:
    """
    mkdir -p ld_ref
    touch ld_ref/snpinfo_mult_${params.ld_panel_type}_hm3
    """
}
