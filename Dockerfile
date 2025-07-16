# Install conda
FROM ubuntu:24.04 AS conda_provider

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        wget ca-certificates && \
    rm -rf /var/lib/apt/lists/*

ARG TARGETARCH
RUN if [ "${TARGETARCH}" = "arm64" ]; then \
     wget -q https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-aarch64.sh -O ./miniconda.sh; \
    else \
     wget -q https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh -O ./miniconda.sh; \
    fi
RUN /bin/bash ./miniconda.sh -b -p /opt/conda && \
    rm ./miniconda.sh && \
    /opt/conda/bin/conda init bash
ENV PATH=/opt/conda/condabin:${PATH}


# Install Verilator
FROM ubuntu:24.04 AS verilator_provider

ARG VERILATOR_URL="https://github.com/verilator/verilator.git"

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        git help2man perl python3 make build-essential ca-certificates \
        autoconf flex bison \
        libfl2 libfl-dev libreadline-dev \
        zlib1g zlib1g-dev && \
    rm -rf /var/lib/apt/lists/*
RUN git clone "${VERILATOR_URL}" && \
    unset VERILATOR_ROOT && \
    cd verilator && \
    git pull && \
    autoconf && \
    ./configure --prefix=/usr/local/verilator && \
    make -j$(nproc) && \
    make install

    
# Install SystemC
FROM ubuntu:24.04 AS systemc_provider
ARG SYSTEMC_VERSION=2.3.4
ARG SYSTEMC_TAR="${SYSTEMC_VERSION}.tar.gz"
ARG SYSTEMC_URL="https://github.com/accellera-official/systemc/archive/refs/tags/${SYSTEMC_TAR}"

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        wget ca-certificates build-essential cmake
RUN wget -q -O "${SYSTEMC_TAR}" "${SYSTEMC_URL}"
RUN tar -xzf "${SYSTEMC_TAR}" && \
    cmake -S systemc-${SYSTEMC_VERSION} \
          -B build \
          -DCMAKE_INSTALL_PREFIX=/usr/local/systemc-${SYSTEMC_VERSION} \
          -DBUILD_SHARED_LIBS=ON \
          -DCMAKE_CXX_STANDARD=17 \
          -DCMAKE_CXX_STANDARD_REQUIRED=ON \
          -DCMAKE_CXX_EXTENSIONS=OFF && \
    cmake --build build --parallel && \
    cmake --install build

# main stage
FROM ubuntu:24.04 AS base

# Parse build arguments
ARG UID=1000
ARG GID=1000
ARG USERNAME="user"
ARG TZ="Asia/Taipei"

# Set environment variables
ENV USER=${USERNAME} \
    HOME=/home/${USERNAME} \
    PATH="${PATH}:/home/${USERNAME}/.local/bin" \
    TZ=${TZ} \
    LC_ALL=en_US.UTF-8

# Setup time zone
RUN ln -snf /usr/share/zoneinfo/${TZ} /etc/localtime && \
    echo ${TZ} > /etc/timezone

# Add support of locale zh_TW
RUN apt-get update && apt-get install -y locales && \
    sed -i 's/# en_US.UTF-8/en_US.UTF-8/g' /etc/locale.gen && \
    sed -i 's/# zh_TW.UTF-8/zh_TW.UTF-8/g' /etc/locale.gen && \
    sed -i 's/# zh_TW BIG5/zh_TW BIG5/g' /etc/locale.gen && \
    locale-gen && \
    dpkg-reconfigure --frontend=noninteractive locales && \
    update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8

# Add Non-root user account
RUN mkdir -p /etc/sudoers.d && \
    groupadd -o -g ${GID} "${USERNAME}" && \
    useradd -o -u ${UID} -m -s /bin/bash -g ${GID} "${USERNAME}" && \
    echo "${USERNAME} ALL = NOPASSWD: ALL" > /etc/sudoers.d/"${USERNAME}" && \
    chmod 0440 /etc/sudoers.d/"${USERNAME}" && \
    passwd -d "${USERNAME}"

# User account configuration
RUN mkdir -p /home/"${USERNAME}"/.ssh && \
    mkdir -p /home/"${USERNAME}"/.vscode-server && \
    mkdir -p /home/"${USERNAME}"/projects
RUN chown -R ${UID}:${GID} /home/"${USERNAME}"

ENV CORE_TOOLS=" \
    apt-utils \
    sudo \
    vim \
    git \
"

ENV WEB_TOOLS=" \
    curl \
    wget \
    ca-certificates \
"

ENV DEVELOPMENT_TOOLS=" \
    build-essential \
"

ENV PYTHON_PACKAGES=" \
    python3 \
    python3-pip \
"

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      ${CORE_TOOLS} \
      ${WEB_TOOLS} \
      ${DEVELOPMENT_TOOLS} \
      ${PYTHON_PACKAGES} && \
    rm -rf /var/lib/apt/lists/*

# Copy Miniconda from the build stage and fix ownership
COPY --from=conda_provider /opt/conda /opt/conda
RUN chown -R ${UID}:${GID} /opt/conda
ENV PATH=/opt/conda/condabin:${PATH}

# Copy Verilator from the build stage and set environment variables
COPY --from=verilator_provider /usr/local/verilator /usr/local/verilator
ENV PATH="/usr/local/verilator/bin:${PATH}"

# Copy SystemC from the build stage and set environment variables
ARG SYSTEMC_VERSION=2.3.4
COPY --from=systemc_provider /usr/local/systemc-${SYSTEMC_VERSION} /usr/local/systemc-${SYSTEMC_VERSION}
ENV SYSTEMC_HOME="/usr/local/systemc-${SYSTEMC_VERSION}"
ENV SYSTEMC_CXXFLAGS="-I${SYSTEMC_HOME}/include" \
    SYSTEMC_LDFLAGS="-L${SYSTEMC_HOME}/lib \
                     -L${SYSTEMC_HOME}/lib-linux \
                     -L${SYSTEMC_HOME}/lib-linux64 \
                     -lsystemc"

# Expose SystemC headers and libraries path to the toolchain
ENV CPATH="${SYSTEMC_HOME}/include:" \
    LIBRARY_PATH="${SYSTEMC_HOME}/lib:${SYSTEMC_HOME}/lib-linux:${SYSTEMC_HOME}/lib-linux64:"
# Register runtime library paths and refresh the dynamic linker cache
RUN for d in lib lib-linux lib-linux64; do \
        if [ -d "${SYSTEMC_HOME}/${d}" ]; then \
            echo "${SYSTEMC_HOME}/${d}" > /etc/ld.so.conf.d/systemc-${d}.conf; \
        fi; \
    done && ldconfig

# Copy the eman script to the container
COPY ./scripts/eman.sh /usr/local/bin/eman
RUN chmod +x /usr/local/bin/eman
# Make sure the eman script can be executed by the user
ENV PATH="/usr/local/bin:${PATH}"

# Set the default user
USER ${USERNAME}

# Set the working directory
WORKDIR /home/"${USERNAME}"

CMD [ "/bin/bash" ]