// One violin plot of the SNP weights of every score group, phenotype and ancestry.
process MAKE_PGS_VIOLINPLOTS {
    label 'process_single'
    publishDir "${params.outdir}/Plots", mode: params.publish_dir_mode

    input:
    path(weight_files, stageAs: 'in/*')

    output:
    path('combined_PGS_violinplot.png'), emit: plot

    script:
    """
    make_pgs_violinplots.py --out combined_PGS_violinplot.png ${weight_files}
    """

    stub:
    """
    touch combined_PGS_violinplot.png
    """
}
