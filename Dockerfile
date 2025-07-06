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
    mkdir -p /home/"${USERNAME}"/projects && \
    mkdir -p /home/"${USERNAME}"/.local
RUN chown -R ${UID}:${GID} /home/"${USERNAME}"

# Set the default user
USER ${USERNAME}

# Set the working directory
WORKDIR /home/"${USERNAME}"

CMD [ "/bin/bash" ]