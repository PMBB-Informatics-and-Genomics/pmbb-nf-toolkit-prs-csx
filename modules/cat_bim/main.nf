// The per-ancestry .bim files of one score group and phenotype -> one target .bim for PRS-CSx.
process CAT_BIM {
    label 'process_single'
    tag "${score_group}.${pheno}"
    publishDir "${params.outdir}/bim_files", mode: params.publish_dir_mode

    input:
    tuple val(score_group), val(pheno), path(bims, stageAs: 'in/*')

    output:
    tuple val(score_group), val(pheno), path("${score_group}.${pheno}.bim_file.bim"), emit: bim

    script:
    """
    cat_bim.py --out ${score_group}.${pheno}.bim_file.bim ${bims}
    """

    stub:
    """
    touch ${score_group}.${pheno}.bim_file.bim
    """
}
