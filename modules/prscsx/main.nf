// PRS-CSx for one score group, phenotype and chromosome, with all of the group's ancestries at once.
process PRSCSX {
    label 'process_medium'
    tag "${score_group}.${pheno}.chr${chromosome}"
    publishDir "${params.outdir}/PRScsx_output/chromosome_separated_outputs", mode: params.publish_dir_mode

    input:
    tuple val(score_group), val(pheno), val(ancestries), val(sample_sizes), path(sst_files), path(bim), val(chromosome)
    path(ld_ref)

    output:
    tuple val(score_group), val(pheno), val(chromosome), path("${score_group}.${pheno}.PRScsx_*_pst_eff_*_chr${chromosome}.txt"), emit: weights

    script:
    def phi = params.param_phi.toString() == 'auto' ? '' : "--phi=${params.param_phi}"
    def py_bool = { v -> v ? 'True' : 'False' }
    """
    export OMP_NUM_THREADS=${task.cpus} MKL_NUM_THREADS=${task.cpus} OPENBLAS_NUM_THREADS=${task.cpus} NUMEXPR_NUM_THREADS=${task.cpus}
    PRScsx.py \\
        --ref_dir=${ld_ref} \\
        --bim_prefix=${bim.baseName} \\
        --sst_file=${sst_files.join(',')} \\
        --n_gwas=${sample_sizes.join(',')} \\
        --pop=${ancestries.join(',')} \\
        --out_dir=. \\
        --out_name=${score_group}.${pheno}.PRScsx \\
        --a=${params.param_a} \\
        --b=${params.param_b} \\
        ${phi} \\
        --n_iter=${params.mcmc_iterations} \\
        --n_burnin=${params.mcmc_burnin} \\
        --thin=${params.mcmc_thinning_factor} \\
        --chrom=${chromosome} \\
        --meta=${py_bool(params.meta_flag)} \\
        --write_pst=${py_bool(params.write_posterior_samples)} \\
        --seed=${params.seed}
    """

    stub:
    def pops = ancestries + (params.meta_flag ? ['META'] : [])
    """
    for pop in ${pops.join(' ')}; do
        touch ${score_group}.${pheno}.PRScsx_\${pop}_pst_eff_a1_b0.5_phiauto_chr${chromosome}.txt
    done
    """
}
