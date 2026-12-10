// One sumstats file -> PRS-CSx input (SNP A1 A2 BETA|OR P|SE) and a .bim of the matched SNPs.
process MAKE_PRSCSX_INPUT {
    label 'process_medium'
    tag "${cohort}.${pheno}"
    publishDir "${params.outdir}/${cohort}", mode: params.publish_dir_mode

    input:
    tuple val(score_group), val(cohort), val(ancestry), val(pheno), val(sample_size), path(sumstats)

    output:
    tuple val(score_group), val(pheno), val(ancestry), val(sample_size), path("${ancestry}.${pheno}.${score_group}.PRScsx_input.txt"), emit: input
    tuple val(score_group), val(pheno), path("${ancestry}.${pheno}.${score_group}.bim_file.bim"), emit: bim

    script:
    def c = params.sumstats_colnames
    """
    make_prscsx_input.py \\
        --sumstats '${sumstats}' \\
        --ancestry '${ancestry}' \\
        --pheno '${pheno}' \\
        --score-group '${score_group}' \\
        --chr-col '${c.chr_colname}' \\
        --pos-col '${c.pos_colname}' \\
        --a1-col '${c.a1_colname}' \\
        --a2-col '${c.a2_colname}' \\
        --quant-col '${c.quant_beta_or_colname}' \\
        --bin-col '${c.bin_beta_or_colname}' \\
        --p-se-col '${c.pval_se_colname}' \\
        --genome-build '${params.genome_build}' \\
        --ld-panel-type '${params.ld_panel_type}'
    """

    stub:
    """
    touch ${ancestry}.${pheno}.${score_group}.PRScsx_input.txt
    touch ${ancestry}.${pheno}.${score_group}.bim_file.bim
    """
}
