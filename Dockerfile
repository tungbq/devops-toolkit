# Use the official Ubuntu 24.04 base image
ARG UBUNTU_VERSION=24.04
FROM ubuntu:${UBUNTU_VERSION}

# Set environment variables to avoid interactive installation prompts
ARG DEBIAN_FRONTEND=noninteractive
ARG TZ=UTC

# Install required packages + Python in a single layer so the apt cache
# never lingers in the image (deleting it in a later layer does not shrink
# the layer that downloaded it).
# Package names below are Ubuntu 24.04 (noble)'s post 64-bit-time_t-transition
# names: libicu74 (was libicu70), libssl3t64 (was libssl3), libgcc-s1 (was
# libgcc1), liblttng-ust1t64 (was liblttng-ust1).
ARG PYTHON_VERSION=3.12
# apt-get upgrade picks up security fixes published after the base image was built
RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    gnupg \
    lsb-release \
    git \
    jq \
    wget \
    unzip \
    zip \
    openssh-client \
    bash-completion \
    bind9-dnsutils \
    fzf \
    iputils-ping \
    less \
    make \
    mtr-tiny \
    nano \
    netcat-openbsd \
    ripgrep \
    rsync \
    shellcheck \
    tmux \
    traceroute \
    vim \
    locales \
    gss-ntlmssp \
    libicu74 \
    libssl3t64 \
    libc6 \
    libgcc-s1 \
    libgssapi-krb5-2 \
    liblttng-ust1t64 \
    libstdc++6 \
    zlib1g \
    python${PYTHON_VERSION} && \
    ln -sf /usr/bin/python${PYTHON_VERSION} /usr/bin/python3 && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# Install pip for Python 3.12
# --break-system-packages: Ubuntu 24.04 marks the system Python as
# "externally managed" (PEP 668) and refuses plain pip installs. That
# protection exists to stop pip from fighting apt on a general-purpose
# system - it doesn't apply here, since this container's system Python
# is entirely dedicated to running this toolkit.
RUN curl -fsSL https://bootstrap.pypa.io/get-pip.py -o get-pip.py && \
    python3 get-pip.py --break-system-packages && \
    rm get-pip.py

# Install Ansible
# cryptography is pinned explicitly (rather than left to ansible-core's
# transitive resolution) because older wheels bundle a vulnerable OpenSSL
ARG ANSIBLE_VERSION=2.21.7
ARG CRYPTOGRAPHY_VERSION=50.0.2
RUN python3 -m pip install --break-system-packages ansible-core==${ANSIBLE_VERSION} cryptography==${CRYPTOGRAPHY_VERSION}

# Every download below picks the build matching the image architecture
# (amd64 or arm64) and, where upstream publishes a checksum, verifies it.

# Install Terraform
ARG TERRAFORM_VERSION=1.17.3
RUN mkdir /tmp/terraform_env/ && \
    cd /tmp/terraform_env/ && \
    ARCH=$(dpkg --print-architecture) && \
    ZIP=terraform_${TERRAFORM_VERSION}_linux_${ARCH}.zip && \
    curl -fsSLO "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/${ZIP}" && \
    curl -fsSLO "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_SHA256SUMS" && \
    grep " ${ZIP}$" terraform_${TERRAFORM_VERSION}_SHA256SUMS | sha256sum -c - && \
    unzip ${ZIP} && \
    cp terraform /usr/local/bin/ && \
    rm -rf /tmp/terraform_env/

# Install Kubectl
ARG KUBECTL_VERSION=1.38.0
RUN mkdir /tmp/kubectl_env/ && \
    cd /tmp/kubectl_env/ && \
    URL="https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/$(dpkg --print-architecture)/kubectl" && \
    curl -fsSLO "$URL" && \
    echo "$(curl -fsSL "$URL.sha256")  kubectl" | sha256sum -c - && \
    chmod +x kubectl && \
    mv ./kubectl /usr/local/bin/kubectl && \
    rm -rf /tmp/kubectl_env/

# Install Helm
ARG HELM_VERSION=3.22.2
RUN mkdir /tmp/helm_env/ && \
    cd /tmp/helm_env/ && \
    ARCH=$(dpkg --print-architecture) && \
    TAR=helm-v${HELM_VERSION}-linux-${ARCH}.tar.gz && \
    curl -fsSLO "https://get.helm.sh/${TAR}" && \
    curl -fsSL "https://get.helm.sh/${TAR}.sha256sum" | sha256sum -c - && \
    tar -xzf ${TAR} && \
    mv linux-${ARCH}/helm /usr/local/bin/helm && \
    rm -rf /tmp/helm_env/

# Install yq
# The checksum file holds many hash types per line, SHA-256 is found by its
# position in checksums_hashes_order
ARG YQ_VERSION=4.55.1
RUN mkdir /tmp/yq_env/ && \
    cd /tmp/yq_env/ && \
    BIN=yq_linux_$(dpkg --print-architecture) && \
    URL="https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}" && \
    curl -fsSL --remote-name-all "${URL}/${BIN}" "${URL}/checksums" "${URL}/checksums_hashes_order" && \
    COLUMN=$(($(grep -n '^SHA-256$' checksums_hashes_order | cut -d: -f1) + 1)) && \
    echo "$(awk -v bin="$BIN" -v col="$COLUMN" '$1 == bin { print $col }' checksums)  ${BIN}" | sha256sum -c - && \
    install -m 755 ${BIN} /usr/local/bin/yq && \
    rm -rf /tmp/yq_env/

# Install kubelogin, needed by kubectl to sign in to AKS with Microsoft Entra ID
ARG KUBELOGIN_VERSION=0.2.23
RUN mkdir /tmp/kubelogin_env/ && \
    cd /tmp/kubelogin_env/ && \
    ARCH=$(dpkg --print-architecture) && \
    ZIP=kubelogin-linux-${ARCH}.zip && \
    URL="https://github.com/Azure/kubelogin/releases/download/v${KUBELOGIN_VERSION}/${ZIP}" && \
    curl -fsSLO "${URL}" && \
    echo "$(curl -fsSL "${URL}.sha256" | cut -d' ' -f1)  ${ZIP}" | sha256sum -c - && \
    unzip ${ZIP} && \
    install -m 755 bin/linux_${ARCH}/kubelogin /usr/local/bin/kubelogin && \
    rm -rf /tmp/kubelogin_env/

# Install mise, which adds more tools and other versions without a new image
ARG MISE_VERSION=2027.1.0
RUN mkdir /tmp/mise_env/ && \
    cd /tmp/mise_env/ && \
    BIN=mise-v${MISE_VERSION}-linux-$(dpkg --print-architecture | sed 's/^amd64$/x64/') && \
    URL="https://github.com/jdx/mise/releases/download/v${MISE_VERSION}" && \
    curl -fsSLO "${URL}/${BIN}" && \
    curl -fsSL "${URL}/SHASUMS256.txt" | grep " ./${BIN}$" | sha256sum -c - && \
    install -m 755 ${BIN} /usr/local/bin/mise && \
    rm -rf /tmp/mise_env/

# Install GitHub CLI
ARG GH_VERSION=2.108.0
RUN mkdir /tmp/gh_env/ && \
    cd /tmp/gh_env/ && \
    DIR=gh_${GH_VERSION}_linux_$(dpkg --print-architecture) && \
    URL="https://github.com/cli/cli/releases/download/v${GH_VERSION}" && \
    curl -fsSLO "${URL}/${DIR}.tar.gz" && \
    curl -fsSL "${URL}/gh_${GH_VERSION}_checksums.txt" | grep " ${DIR}.tar.gz$" | sha256sum -c - && \
    tar -xzf ${DIR}.tar.gz && \
    cp ${DIR}/bin/gh /usr/local/bin/gh && \
    rm -rf /tmp/gh_env/

# Install AwsCLI
ARG AWSCLI_VERSION=2.44.8
RUN mkdir /tmp/awscli_env/ && \
    cd /tmp/awscli_env/ && \
    curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m)-${AWSCLI_VERSION}.zip" -o awscli.zip && \
    unzip -q awscli.zip && \
    ./aws/install && \
    rm -rf /tmp/awscli_env/

# Install AzureCLI
ARG AZURECLI_VERSION=2.94.1
RUN mkdir -p /etc/apt/keyrings && \
    curl -sLS https://packages.microsoft.com/keys/microsoft.asc | \
    gpg --dearmor | \
    tee /etc/apt/keyrings/microsoft.gpg > /dev/null && \
    chmod go+r /etc/apt/keyrings/microsoft.gpg && \
    AZ_DIST=$(lsb_release -cs) && \
    echo "deb [arch=`dpkg --print-architecture` signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/azure-cli/ $AZ_DIST main" | \
    tee /etc/apt/sources.list.d/azure-cli.list && \
    apt-get update && \
    apt-get install --no-install-recommends -y azure-cli=$AZURECLI_VERSION-1~$AZ_DIST && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    # azure-cli vendors its own venv under /opt/az with its own pinned deps,
    # separate from the system pip environment - patch its cryptography too.
    # Use "python3 -m pip", not the "pip" console script: azure-cli's deb
    # ships that script with a shebang baked in from Microsoft's own build
    # environment (/mnt/repo/python_env/bin/python3), which doesn't exist here.
    # pip and semver are upgraded for the same reason.
    /opt/az/bin/python3 -m pip install --no-cache-dir --break-system-packages --upgrade \
      pip "cryptography==${CRYPTOGRAPHY_VERSION}" "semver==3.1.3"

# Install Google Cloud CLI
ARG GCLOUD_VERSION=596.0.2
RUN mkdir -p /tmp/gcloud_env/ && \
    cd /tmp/gcloud_env/ && \
    GCLOUD_ARCH=$(uname -m | sed 's/^aarch64$/arm/') && \
    wget "https://dl.google.com/dl/cloudsdk/channels/rapid/downloads/google-cloud-cli-${GCLOUD_VERSION}-linux-${GCLOUD_ARCH}.tar.gz" && \
    tar -xzf google-cloud-cli-${GCLOUD_VERSION}-linux-${GCLOUD_ARCH}.tar.gz -C /opt && \
    /opt/google-cloud-sdk/install.sh --quiet --usage-reporting=false --path-update=false --command-completion=false --rc-path=/dev/null && \
    ln -sf /opt/google-cloud-sdk/bin/gcloud /usr/local/bin/gcloud && \
    ln -sf /opt/google-cloud-sdk/bin/gsutil /usr/local/bin/gsutil && \
    ln -sf /opt/google-cloud-sdk/bin/bq /usr/local/bin/bq && \
    # gcloud vendors its own bundled Python under platform/bundledpythonunix
    # with its own pinned deps, separate from the system pip environment -
    # patch its cryptography too (same issue as azure-cli's /opt/az venv).
    # gcloud also vendors pyOpenSSL, which imports cryptography's internal
    # OpenSSL bindings directly - bumping cryptography alone (even with
    # --no-deps, even with full --upgrade resolution, since pyOpenSSL isn't
    # a *dependency* of cryptography so neither approach touches it) leaves
    # pyOpenSSL calling attributes cryptography's bindings no longer expose
    # ("AttributeError: module 'lib' has no attribute 'GEN_EMAIL'"). Bump
    # both together, pinned to versions PyPI declares compatible with each
    # other, and use --no-deps so nothing else in the pinned snapshot moves.
    BUNDLED_PY=$(find /opt/google-cloud-sdk/platform/bundledpythonunix -maxdepth 2 -type f -name "python3*" ! -name "*-config" | head -1) && \
    "$BUNDLED_PY" -m pip install --no-cache-dir --break-system-packages --force-reinstall --no-deps \
      "cryptography==${CRYPTOGRAPHY_VERSION}" "pyOpenSSL==26.5.1" && \
    # gsutil vendors urllib3's entire source tree, including urllib3's own
    # test-only dummy TLS server fixtures (dead weight here, and their
    # checked-in dummy private keys trip vulnerability scanners as if they
    # were real secrets)
    rm -rf /opt/google-cloud-sdk/platform/gsutil/third_party/urllib3/dummyserver && \
    rm -rf /tmp/gcloud_env/

# PowerShell Installation
# The tarball is used because upstream ships it for both amd64 and arm64;
# its runtime libraries are installed in the first apt layer.
ARG PS_VERSION=7.7.1
ARG PS_INSTALL_VERSION=7

RUN PS_ARCH=$(dpkg --print-architecture | sed 's/^amd64$/x64/') && \
    mkdir -p /opt/microsoft/powershell/${PS_INSTALL_VERSION} && \
    curl -fsSL "https://github.com/PowerShell/PowerShell/releases/download/v${PS_VERSION}/powershell-${PS_VERSION}-linux-${PS_ARCH}.tar.gz" -o /tmp/powershell.tar.gz && \
    tar -xzf /tmp/powershell.tar.gz -C /opt/microsoft/powershell/${PS_INSTALL_VERSION} && \
    rm /tmp/powershell.tar.gz

ENV DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=false \
    LC_ALL=en_US.UTF-8 \
    LANG=en_US.UTF-8 \
    PS_INSTALL_FOLDER=/opt/microsoft/powershell/$PS_INSTALL_VERSION \
    PSModuleAnalysisCachePath=/var/cache/microsoft/powershell/PSModuleAnalysisCache/ModuleAnalysisCache \
    POWERSHELL_DISTRIBUTION_CHANNEL=PSDocker-Ubuntu-24.04

RUN locale-gen $LANG && update-locale && \
    export POWERSHELL_TELEMETRY_OPTOUT=1 && \
    chmod a+x,o-w ${PS_INSTALL_FOLDER}/pwsh && \
    ln -sf ${PS_INSTALL_FOLDER}/pwsh /usr/bin/pwsh && \
    pwsh -NoLogo -NoProfile -Command " \
        \$ErrorActionPreference = 'Stop' ; \
        \$ProgressPreference = 'SilentlyContinue' ; \
        \$maxTries = 0 ; \
        while(!(Test-Path -Path \$env:PSModuleAnalysisCachePath)) {  \
            Write-Host 'Waiting for $env:PSModuleAnalysisCachePath' ; \
            Start-Sleep -Seconds 6 ; \
            \$maxTries++ ; \
            if(\$maxTries -gt 20) {  \
                Write-Error 'Failed to create $env:PSModuleAnalysisCachePath' ; \
                exit 1 ; \
            } ; \
        }"

# Tools that "mise install" adds to the saved folder, see daily-tools/config.toml
COPY daily-tools/ /etc/mise/
# Tools installed with mise come first, so a project can use its own version
ENV PATH=/root/.local/share/mise/shims:$PATH

COPY toolkit.bashrc /usr/local/share/toolkit.bashrc
RUN echo '. /usr/local/share/toolkit.bashrc' >> /root/.bashrc && \
    # Mounted code belongs to the host user, and git refuses folders of another
    # user. That check protects shared machines, this container has one user.
    git config --system --add safe.directory '*'

# Set the working directory
WORKDIR /root

# Adding tooling samples
COPY samples/ /root/samples/
RUN chmod +x /root/samples/run_sample.sh

# Reset environment variables
ENV DEBIAN_FRONTEND teletype
ENV TZ=""

# Copy the entrypoint script into the container
COPY entrypoint.sh /usr/local/bin/entrypoint.sh

# Make the entrypoint script executable
RUN chmod +x /usr/local/bin/entrypoint.sh

# Set the entrypoint to the entrypoint script
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

# Define the default command to run when the container starts
CMD ["/bin/bash"]
