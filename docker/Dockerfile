# Build context is docker/ only (CI builds it with `docker build docker/`). Never COPY pipeline
# code here: Nextflow stages bin/ itself.
#
# Contents: Python 3.11 + numpy/scipy/h5py/pandas/seaborn (micromamba), PRS-CSx at a pinned
# commit, and the PRS-CSx SNP maps (rsID -> b37 and b38 CHR:BP) that the pipeline uses to
# match summary statistics to the LD panel SNPs.
FROM mambaorg/micromamba:1.5.10

# PRS-CSx commit (getian107/PRScsx). The CI LD stand-in (pmbb-nf-toolkit-test-data
# core-1kg-hg38-panel-prscsx-ld-v1) was tested with this commit.
ARG PRSCSX_COMMIT=bdf5f30e5e5e9aa9f357ec31b4d0eca7d155e9a8

COPY --chown=$MAMBA_USER:$MAMBA_USER environment.yml /tmp/environment.yml
RUN micromamba install -y -n base -f /tmp/environment.yml && micromamba clean -afy

# Tools must be on PATH in the image itself: Singularity/Apptainer skips the micromamba
# entrypoint that activates the env under Docker (CONVENTIONS.md, Image rule).
# PRSCSX_SNP_MAP_DIR is where bin/ scripts find the SNP maps.
ENV PATH=/opt/prscsx/PRScsx:/opt/conda/bin:$PATH \
    PRSCSX_SNP_MAP_DIR=/opt/prscsx/maps \
    PYTHONDONTWRITEBYTECODE=1 \
    MPLCONFIGDIR=/tmp

# PRS-CSx from the GitHub archive of the pinned commit (the base image has no git or curl).
ADD https://github.com/getian107/PRScsx/archive/${PRSCSX_COMMIT}.tar.gz /tmp/prscsx.tar.gz
USER root
RUN mkdir -p /opt/prscsx \
    && tar -xzf /tmp/prscsx.tar.gz -C /opt/prscsx \
    && rm /tmp/prscsx.tar.gz \
    && mv /opt/prscsx/PRScsx-${PRSCSX_COMMIT} /opt/prscsx/PRScsx \
    && rm -rf /opt/prscsx/PRScsx/test_data \
    && chmod 755 /opt/prscsx/PRScsx/PRScsx.py \
    && chmod -R a+rX /opt/prscsx

# SNP maps (SNPINFO_ID, b37_CHR_BP, b38_CHR_BP), kept gzipped. Checked against the sums of the
# uncompressed files the legacy workbench image used.
COPY maps/ /opt/prscsx/maps/
RUN cd /opt/prscsx/maps \
    && for f in snpinfo_mult_1kg_hm3_map_b37_b38 snpinfo_mult_ukbb_hm3_map_b37_b38; do \
         echo "$(grep " $f\$" SHA256SUMS.uncompressed | cut -d' ' -f1)  -" > /tmp/sum \
         && gzip -dc "$f.gz" | sha256sum -c /tmp/sum || exit 1; \
       done \
    && rm /tmp/sum \
    && chmod -R a+rX /opt/prscsx/maps

USER $MAMBA_USER
# Smoke test, last. Exec form skips micromamba's activating SHELL, so this runs the way
# Singularity does; CI runs it again without the entrypoint, as a non-root user.
COPY smoke.sh /usr/local/bin/nftk-smoke
RUN ["/bin/sh", "/usr/local/bin/nftk-smoke"]

# Build (context is docker/):
#   docker build -t pennbiobank/prs-csx:<version> docker/
