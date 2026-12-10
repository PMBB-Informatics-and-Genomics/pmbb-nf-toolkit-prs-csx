// The per-chromosome PRS-CSx weights of one score group, phenotype and ancestry (or META) -> one file.
process CAT_PRSCSX_OUTPUTS {
    label 'process_low'
    tag "${ancestry}.${pheno}.${score_group}"
    publishDir "${params.outdir}/PRScsx_output/concatenated_outputs", mode: params.publish_dir_mode

    input:
    tuple val(score_group), val(ancestry), val(pheno), path(chr_files, stageAs: 'in/*'), val(cohort)

    output:
    tuple val(score_group), val(cohort), val(ancestry), val(pheno), path("${ancestry}.${pheno}.${score_group}.PRScsx_output.txt"), emit: weights

    script:
    def b38 = params.b38_output_genome_build ? '--b38' : ''
    """
    cat_prscsx_outputs.py \\
        --out ${ancestry}.${pheno}.${score_group}.PRScsx_output.txt \\
        --ld-panel-type ${params.ld_panel_type} \\
        ${b38} \\
        ${chr_files}
    """

    stub:
    """
    touch ${ancestry}.${pheno}.${score_group}.PRScsx_output.txt
    """
}
