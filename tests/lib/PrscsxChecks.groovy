// Shared checks for the PRS-CSx pipeline tests.
class PrscsxChecks {

    static List<String> header(String path) {
        new File(path).withReader { it.readLine().split('\t') as List }
    }

    static List<List<String>> rows(String path) {
        def lines = new File(path).readLines()
        lines.drop(1).collect { it.split('\t') as List }
    }

    // A concatenated weights file: expected columns, at least one row, chromosomes from the
    // requested list, finite numeric scores. Returns the rows.
    static List<List<String>> checkWeights(String path, List<Integer> chromosomes, List<String> scoreCols = ['PGS']) {
        assert new File(path).exists() : "missing ${path}"
        assert header(path) == ['CHR', 'RSID', 'POS', 'A1', 'A2'] + scoreCols : "unexpected header in ${path}: ${header(path)}"
        def r = rows(path)
        assert r : "no rows in ${path}"
        def chrs = chromosomes.collect { it.toString() } as Set
        r.each { row ->
            assert row.size() == 5 + scoreCols.size()
            assert row[0] in chrs : "chromosome ${row[0]} not requested (${path})"
            assert row[1].startsWith('rs')
            assert row[2] ==~ /\d+/
            row.drop(5).each { v ->
                def d = v as double
                assert !d.isNaN() && !d.isInfinite()
            }
        }
        return r
    }

    static Map manifest(String outdir) {
        new groovy.json.JsonSlurper().parse(new File("${outdir}/manifest.json"))
    }
}
