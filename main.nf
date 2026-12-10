#!/usr/bin/env nextflow
/*
 * pmbb-nf-toolkit-prs-csx
 *
 * Multi-ancestry polygenic score weights with PRS-CSx. For each score group and phenotype, the
 * GWAS summary statistics of every ancestry in the group are matched to the PRS-CSx SNP set,
 * PRS-CSx runs per chromosome on all of them at once, and the per-chromosome posterior SNP
 * effects are joined into one weights file per ancestry (plus META with --meta_flag).
 *
 * Inputs: a descriptor CSV (one row per GWAS: cohort, LD panel ancestry, phenotype, sample size,
 * sumstats path) and a PRS-CSx LD reference (--ld_directory, or --ld_ref_files to stage and unpack
 * the downloaded files). See README.md.
 */

nextflow.enable.dsl = 2

include { validateParameters } from 'plugin/nf-schema'

include { PREPARE_LD_REF }       from './modules/prepare_ld_ref'
include { MAKE_PRSCSX_INPUT }    from './modules/make_prscsx_input'
include { CAT_BIM }              from './modules/cat_bim'
include { PRSCSX }               from './modules/prscsx'
include { CAT_PRSCSX_OUTPUTS }   from './modules/cat_prscsx_outputs'
include { MAKE_PGS_VIOLINPLOTS } from './modules/make_pgs_violinplots'

def checkRequired() {
    def ld = [params.ld_directory, params.ld_ref_files].findAll { it }
    if (ld.size() != 1) {
        error "Give exactly one of --ld_directory or --ld_ref_files"
    }
    def missing = ['cohort_colname', 'ld_ref_ancestry_colname', 'phenotype_colname', 'sample_size_colname', 'sumstats_full_filepath_colname']
        .findAll { !params.input_descriptor_table_colnames[it] }
    missing += ['chr_colname', 'pos_colname', 'a1_colname', 'a2_colname', 'quant_beta_or_colname', 'bin_beta_or_colname', 'pval_se_colname']
        .findAll { !params.sumstats_colnames[it] }
    if (missing) {
        error "Missing keys in input_descriptor_table_colnames / sumstats_colnames: ${missing.join(', ')}"
    }
    if (params.mcmc_burnin >= params.mcmc_iterations) {
        error "--mcmc_burnin (${params.mcmc_burnin}) must be smaller than --mcmc_iterations (${params.mcmc_iterations})"
    }
}

// Descriptor rows -> [score_group, cohort, ancestry, pheno, sample_size, sumstats]. A cohort can be in
// several score groups. PRS-CSx takes one GWAS per ancestry, so each score group + phenotype may name
// an ancestry only once.
def readDescriptor() {
    def cols = params.input_descriptor_table_colnames
    def descriptor = file(params.input_descriptor_table_filename, checkIfExists: true)
    def rows = descriptor.splitCsv(header: true, strip: true)
    if (!rows) error "No rows in ${params.input_descriptor_table_filename}"
    def header = rows[0].keySet()
    def absent = cols.values().findAll { !(it in header) }
    if (absent) error "Columns ${absent} not in ${params.input_descriptor_table_filename} (header: ${header})"

    def groups = params.prscsx_group_cohort_map
    def out = []
    rows.each { r ->
        def cohort = r[cols.cohort_colname]
        def inGroups = groups.findAll { g, cohorts -> cohort in (cohorts instanceof Collection ? cohorts : [cohorts]) }.keySet()
        if (!inGroups) {
            log.warn "Cohort ${cohort} is in no prscsx_group_cohort_map group; its rows are skipped"
        }
        def path = r[cols.sumstats_full_filepath_colname].replace('${launchDir}', launchDir.toString())
        def n = r[cols.sample_size_colname]
        if (!(n ==~ /\d+/)) error "Sample size '${n}' for cohort ${cohort} is not a whole number"
        inGroups.each { g ->
            out << [g, cohort, r[cols.ld_ref_ancestry_colname].toUpperCase(), r[cols.phenotype_colname], n as int, file(path, checkIfExists: true)]
        }
    }
    out.groupBy { [it[0], it[3]] }.each { k, v ->
        def dup = v.countBy { it[2] }.findAll { anc, c -> c > 1 }.keySet()
        if (dup) error "Score group ${k[0]}, phenotype ${k[1]}: ancestry ${dup} appears more than once (PRS-CSx takes one GWAS per ancestry)"
    }
    if (!out) error "No descriptor rows belong to a prscsx_group_cohort_map group"
    return out
}

workflow {
    validateParameters()
    checkRequired()

    rows = readDescriptor()
    sumstats = Channel.fromList(rows)

    // LD reference directory
    if (params.ld_directory) {
        ld_ref = Channel.value(file(params.ld_directory, checkIfExists: true))
    } else {
        ld_files = params.ld_ref_files instanceof Collection ? params.ld_ref_files : params.ld_ref_files.tokenize(',')
        ld_ref = PREPARE_LD_REF(Channel.fromList(ld_files.collect { file(it.trim(), checkIfExists: true) }).collect()).ld_ref
    }

    MAKE_PRSCSX_INPUT(sumstats)

    // one target .bim per score group + phenotype (union of the ancestries' matched SNPs)
    CAT_BIM(MAKE_PRSCSX_INPUT.out.bim.groupTuple(by: [0, 1]))

    // [group, pheno, [ancestries], [n], [sst files]] in ancestry order, + bim, x chromosomes
    prscsx_in = MAKE_PRSCSX_INPUT.out.input
        .groupTuple(by: [0, 1])
        .map { g, ph, ancs, ns, files ->
            def s = [ancs, ns, files].transpose().sort { it[0] }.transpose()
            [g, ph, s[0], s[1], s[2]]
        }
        .join(CAT_BIM.out.bim, by: [0, 1])
        .combine(Channel.fromList(params.chromosome_list))

    PRSCSX(prscsx_in, ld_ref)

    // per-chromosome files -> [group, ancestry, pheno, [files]] + the cohort name (META_<group> for META)
    cohorts = Channel.fromList(rows.collect { g, c, anc, ph, n, f -> [g, anc, ph, c] })
    if (params.meta_flag) {
        cohorts = cohorts.concat(Channel.fromList(rows.collect { g, c, anc, ph, n, f -> [g, 'META', ph, "META_${g}".toString()] }.unique()))
    }
    per_ancestry = PRSCSX.out.weights
        .transpose()
        .map { g, ph, chr, f ->
            def m = f.name =~ /\.PRScsx_(.+?)_pst_eff_/
            [g, m[0][1], ph, f]
        }
        .groupTuple(by: [0, 1, 2])
        .map { g, anc, ph, files -> [g, anc, ph, files.sort { it.name }] }
        .join(cohorts, by: [0, 1, 2])

    CAT_PRSCSX_OUTPUTS(per_ancestry)

    MAKE_PGS_VIOLINPLOTS(CAT_PRSCSX_OUTPUTS.out.weights.map { it[4] }.toSortedList { a, b -> a.name <=> b.name })
}

// manifest.json per the I/O standard v0 (pmbb-geno-pheno-toolkit standards/v0/manifest.schema.json)
def runParams() {
    new TreeMap(params.findAll { k, v -> !(k instanceof String && k.contains('-')) && !(k in ['help', 'helpFull', 'showHidden']) })
}

def writeRunManifest() {
    def outdir = file(params.outdir)
    def formatOf = { String rel ->
        def name = rel.tokenize('/').last().toLowerCase()
        def ext = name.endsWith('.gz') ? name.tokenize('.')[-2] : name.tokenize('.').last()
        ['tsv', 'csv', 'png', 'html', 'txt', 'json'].contains(ext) ? ext : 'other'
    }
    def skip = ['manifest.json', 'pipeline_report.html', 'pipeline_timeline.html'] as Set
    def outputs = []
    outdir.eachFileRecurse(groovy.io.FileType.FILES) { f ->
        def rel = outdir.relativize(f).toString()
        if (!skip.contains(rel)) outputs << [path: rel, format: formatOf(rel)]
    }
    outputs.sort { it.path }
    def manifest = [
        pipeline   : workflow.manifest.name,
        version    : workflow.manifest.version,
        io_standard: 'v0',
        started    : workflow.start.toString(),
        params     : runParams(),
        outputs    : outputs,
    ]
    outdir.resolve('manifest.json').text = groovy.json.JsonOutput.prettyPrint(groovy.json.JsonOutput.toJson(manifest)) + '\n'
}

workflow.onComplete {
    if (workflow.success && !workflow.stubRun) {
        def summary = file("${params.outdir}/Summary")
        summary.mkdirs()
        summary.resolve('prscsx_params.json').text = groovy.json.JsonOutput.prettyPrint(groovy.json.JsonOutput.toJson(runParams())) + '\n'
        writeRunManifest()
    }
}
