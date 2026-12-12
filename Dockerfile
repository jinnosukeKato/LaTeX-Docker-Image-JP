# tex-env: LuaLaTeX-centric TeX Live image for one-shot `docker run --rm` use.
#
#   builder : official TeX Live image (scheme-small) + extra packages via tlmgr
#   runtime : debian slim + /usr/local/texlive copied from the builder
#
# The official image carries ~1.6 GB of non-TeX packages (JRE, LLVM, GTK, ...);
# copying only the TeX Live tree keeps the final image small. TeX Live binaries
# are statically linked except for libc (xetex additionally needs fontconfig).

ARG TEXLIVE_IMAGE=texlive/texlive:latest-small
ARG RUNTIME_IMAGE=debian:trixie-slim

# =============================================================================
FROM ${TEXLIVE_IMAGE} AS builder
# =============================================================================

COPY docker/texlive-packages.txt /tmp/texlive-packages.txt

# Packages that come with scheme-small but are useless for LuaLaTeX/upLaTeX
# papers: HTML conversion (tex4ht), Chinese/Korean/Thai fonts for the CJK
# package, and the LaTeX development ("-dev") formats. ~200 MB in total.
ARG TL_REMOVE_PACKAGES="\
    tex4ebook make4ht tex4ht \
    shtthesis xecjk ctex cjk wadalab arphic cns uhc zhmetrics zhmetrics-uptex \
    garuda-c90 norasi-c90 fonts-tlwg \
    l3kernel-dev latex-amsmath-dev latex-base-dev latex-bin-dev latex-firstaid-dev \
    latex-graphics-dev latex-lab-dev latex-tools-dev xelatex-dev"

RUN set -eux; \
    tlmgr option docfiles 0; \
    tlmgr option srcfiles 0; \
    tlmgr option autobackup 0; \
    tlmgr update --self --all; \
    tlmgr install $(sed -e 's/#.*//' /tmp/texlive-packages.txt); \
    # remove only what is actually installed (tlmgr fails on absent packages)
    tlmgr info --list --only-installed --data name > /tmp/installed.txt; \
    remove=""; \
    for p in ${TL_REMOVE_PACKAGES}; do \
        if grep -qx "$p" /tmp/installed.txt; then remove="$remove $p"; fi; \
    done; \
    if [ -n "$remove" ]; then tlmgr remove --force $remove; fi; \
    # platex-dev/uplatex-dev stay registered by platex/uplatex but can no longer
    # be built; fmtutil exits 1 when it changes something, so verify explicitly.
    for f in platex-dev uplatex-dev; do fmtutil-sys --disablefmt "$f" >/dev/null 2>&1 || true; done; \
    if fmtutil-sys --listcfg 2>/dev/null | grep -E -- '-dev .*enabled'; then \
        echo "ERROR: -dev formats are still enabled" >&2; exit 1; \
    fi; \
    # drop docs, sources, tlmgr caches/backups and logs
    tlroot="$(kpsewhich -var-value=SELFAUTOPARENT)"; \
    rm -rf "$tlroot/texmf-dist/doc" "$tlroot/texmf-dist/source" \
           "$tlroot"/tlpkg/texlive.tlpdb.main.* "$tlroot"/tlpkg/texlive.tlpdb.[0-9a-f]* \
           "$tlroot"/tlpkg/backups/* "$tlroot/install-tl.log" \
           "$tlroot"/texmf-var/web2c/*.log "$tlroot"/texmf-var/web2c/*/*.log \
           "$tlroot"/texmf-var/web2c/*/*-dev.fmt; \
    mktexlsr; \
    # year- and platform-independent path to the binaries
    ln -s "$tlroot/bin/$(tlmgr print-platform)" /usr/local/texlive/bin; \
    rm -f /tmp/texlive-packages.txt /tmp/installed.txt

# =============================================================================
FROM ${RUNTIME_IMAGE}
# =============================================================================

LABEL org.opencontainers.image.title="tex-env" \
      org.opencontainers.image.description="LuaLaTeX-centric TeX Live (Japanese/English papers) for one-shot docker run"

# perl        : latexmk, latexindent, latexdiff, texcount, tlmgr
# lib*-perl   : modules required by latexindent
# ghostscript : EPS -> PDF conversion (epstopdf) for figures
# libfontconfig1 : xetex
# inkscape    : SVG -> PDF conversion for the svg package (\includesvg); ~290 MB
# fontconfig  : fc-cache, so Inkscape can find the TeX Live Japanese fonts
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        perl libyaml-tiny-perl libfile-homedir-perl libunicode-linebreak-perl \
        ghostscript libfontconfig1 inkscape fontconfig; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/* /var/cache/debconf/*-old /var/log/*

COPY --from=builder /usr/local/texlive /usr/local/texlive

# The container is expected to run as the host user (`--user $(id -u):$(id -g)`),
# an arbitrary UID without a passwd entry or home directory. Everything that
# must be writable at run time therefore lives under /tmp.
#   TEXMFVAR        : per-user TeX caches (luaotfload, luatexja, ...)
#   TEXMFCONFIG     : per-user TeX config (updmap/fmtutil user mode)
#   PAR_GLOBAL_TEMP : biber's self-extraction directory, pre-populated below
ENV PATH=/usr/local/texlive/bin:$PATH \
    HOME=/tmp \
    TEXMFVAR=/tmp/texmf-var \
    TEXMFCONFIG=/tmp/texmf-config \
    PAR_GLOBAL_TEMP=/opt/biber-cache \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

# latexmk system RC file (overridable by the project's own .latexmkrc)
COPY config/latexmkrc /etc/latexmkrc

# Pre-generate caches so that one-shot runs start fast (after exposing the
# Harano Aji fonts to fontconfig/Inkscape, so luaotfload indexes the same set).
#   1. All heavy caches go to TEXMFSYSVAR (read-only at run time, searched via
#      TEXMFCACHE=$TEXMFSYSVAR:$TEXMFVAR): luaotfload font index, OpenType
#      caches and luatexja tables produced by compiling warmup.tex.
#   2. luaotfload looks up its font name index only in the *writable* cache
#      dir, so it is also generated in $TEXMFVAR (world-writable).
#   3. biber (a PAR-packed binary) unpacks ~120 MB on first start; keep that
#      in PAR_GLOBAL_TEMP. The unpacked interpreter is created mode 0750, so
#      open it up for arbitrary UIDs; PAR also needs to create files (XS
#      modules loaded later) and take inc.lock in that directory.
COPY docker/warmup.tex docker/warmup.bib /tmp/warmup/
RUN set -eux; \
    # let Inkscape (fontconfig) render Japanese text with Harano Aji
    printf '<?xml version="1.0"?>\n<!DOCTYPE fontconfig SYSTEM "fonts.dtd">\n<fontconfig><dir>%s</dir></fontconfig>\n' \
        "$(kpsewhich -var-value=TEXMFDIST)/fonts/opentype/public/haranoaji" \
        > /etc/fonts/conf.d/09-texlive-haranoaji.conf; \
    fc-cache -f; \
    sysvar="$(kpsewhich -var-value=TEXMFSYSVAR)"; \
    TEXMFVAR="$sysvar" luaotfload-tool --update --force; \
    cd /tmp/warmup; \
    TEXMFVAR="$sysvar" latexmk -lualatex warmup.tex; \
    test -s warmup.pdf; \
    cd /; \
    rm -rf /tmp/warmup; \
    TEXMFCACHE="$TEXMFVAR" luaotfload-tool --update --force; \
    chmod -R a+rwX "$TEXMFVAR"; \
    chmod -R a+rX "$PAR_GLOBAL_TEMP"; \
    chmod 1777 "$PAR_GLOBAL_TEMP"; \
    chmod 666 "$PAR_GLOBAL_TEMP/inc.lock"

WORKDIR /workdir
CMD ["latexmk", "--version"]
