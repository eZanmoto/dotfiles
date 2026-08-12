# `$0 [--dev]` runs Claude in the build environment of the current project.
#
# The project root is located by searching upwards from the current directory
# for a `build.Dockerfile`. The `org_name` and `proj_name` are extracted from
# the project's `scripts/with_build_env.sh`.
#
# The `--dev` argument runs the build environment in interactive mode with a
# new TTY and using the host network.

set -o errexit

docker_flags=''
while true ; do
    case "$1" in
        --dev)
            docker_flags="
                $docker_flags
                --interactive
                --tty
                --network=host
            "
            shift
            ;;
        --docker-network)
            docker_flags="
                $docker_flags
                --network=$2
            "
            shift 2
            ;;
        --docker-flag)
            docker_flags="
                $docker_flags
                $2
            "
            shift 2
            ;;
        *)
            break
            ;;
    esac
done

# The group ID for the `docker` group on the host can be different from the
# `docker` group created inside the image when installing `docker`. If they're
# different, then a non-root user in the container can't access the host's
# `/var/run/docker.sock` socket because they're not in the correct group. For
# this reason, we get the exact group ID of the `docker` group on the host and
# explicitly add the user to this group ID so that they can access the socket.
host_docker_group_id=$(
    stat \
        --format=%g \
        /var/run/docker.sock
)

# Find the project root by searching upwards for `build.Dockerfile`.
proj_root="$(pwd)"
while [ "$proj_root" != '/' ] && [ ! -f "$proj_root/build.Dockerfile" ] ; do
    proj_root="$(dirname "$proj_root")"
done
if [ ! -f "$proj_root/build.Dockerfile" ] ; then
    echo "No 'build.Dockerfile' found, using Claude from zero"

    proj_root="$(pwd)"
    org_name=trustap

    build_img_name='debian:bookworm'
    claude_img_name="$org_name/claude"

    bash ~/scripts/docker_rbuild.sh \
        "$claude_img_name" \
        latest \
        --build-arg=BUILD_IMG="$build_img_name" \
        --build-arg=USER_ID="$(id --user)" \
        --build-arg=GROUP_ID="$(id --group)" \
        --ssh=default \
        - \
        < "$HOME/etc/claude.Dockerfile"

    # See `scripts/docker_hostpath.sh` for details on `DOCKER_MOUNT_SRC` and
    # `DOCKER_MOUNT_TGT`.
    DOCKER_MOUNT_SRC="$(bash ~/scripts/docker_hostpath.sh "$proj_root")"
    DOCKER_MOUNT_TGT="/host"

    set -x

    # We run the build as the local user (`id --user` and `id --group`) by default
    # so that files will be created on the local filesystem with the correct
    # permissions.
    #
    # We use `--init` so that the signals sent by commands like `docker stop` are
    # handled as expected, which can be useful when cancelling worflows running
    # in build pipelines and allow for faster termination of such processes.
    #
    # `XDG_CACHE_HOME` is used by Go to determine where the build cache should be.
    exec docker run \
            $docker_flags \
            \
            --interactive \
            --tty \
            --network=host \
            --volume=$(bash "$HOME/scripts/docker_hostpath.sh" "$SSH_AUTH_SOCK"):/ssh_agent \
            --env=SSH_AUTH_SOCK=/ssh_agent \
            --volume="$HOME/.ssh/known_hosts":/home/hostuser/.ssh/known_hosts:ro \
            \
            --user="$(id --user):$(id --group)" \
            --rm \
            --init \
            --env=GO111MODULE=on \
            --env=XDG_CACHE_HOME=/tmp/cache \
            --volume="$HOME/.claude":/home/hostuser/.claude \
            \
            --volume="$HOME":/host_home:ro \
            \
            --volume="$DOCKER_MOUNT_SRC":"$DOCKER_MOUNT_TGT" \
            --workdir="$DOCKER_MOUNT_TGT" \
            --group-add="$host_docker_group_id" \
            --volume=/var/run/docker.sock:/var/run/docker.sock \
            --env=DOCKER_MOUNT_SRC="$DOCKER_MOUNT_SRC" \
            --env=DOCKER_MOUNT_TGT="$DOCKER_MOUNT_TGT" \
            "$claude_img_name:latest" \
            bash
fi

echo "Using found 'build.Dockerfile'"

if [ -f "$proj_root/build.env" ] ; then
    docker_flags="
        $docker_flags
        --env-file=$proj_root/build.env
    "
fi

# Extract `org_name` and `proj_name` from the project's
# `scripts/with_build_env.sh`.
build_env_script="$proj_root/scripts/with_build_env.sh"
if [ ! -f "$build_env_script" ] ; then
    echo "couldn't find '$build_env_script'" >&2
    exit 1
fi
org_name=$(
    grep \
            --max-count=1 \
            --perl-regexp \
            --only-matching \
            "^org_name='\K[^']+" \
            "$build_env_script" \
        || true
)
proj_name=$(
    grep \
            --max-count=1 \
            --perl-regexp \
            --only-matching \
            "^proj_name='\K[^']+" \
            "$build_env_script" \
        || true
)
if [ -z "$org_name" ] || [ -z "$proj_name" ] ; then
    echo \
        "couldn't extract 'org_name' or 'proj_name' from '$build_env_script'" \
        >&2
    exit 1
fi

cd "$proj_root"

build_img_name="$org_name/$proj_name.build"

bash ~/scripts/docker_rbuild.sh \
    "$build_img_name" \
    latest \
    --build-arg=USER_ID="$(id --user)" \
    --build-arg=GROUP_ID="$(id --group)" \
    --ssh=default \
    - \
    < build.Dockerfile

claude_img_name="$org_name/$proj_name.claude"

bash ~/scripts/docker_rbuild.sh \
    "$claude_img_name" \
    latest \
    --build-arg=BUILD_IMG="$build_img_name:latest" \
    --build-arg=USER_ID="$(id --user)" \
    --build-arg=GROUP_ID="$(id --group)" \
    --ssh=default \
    - \
    < "$HOME/etc/claude.Dockerfile"

# We use named volumes to keep the Go caches between builds. We make them
# writable by anyone because we run the build as the local user (`id --user`
# and `id --group`), and the volumes are owned by root by default.
#
# We recursively set the permissions because `/go/pkg/mod` is initially
# created and populated by `root` when the image is built (e.g. by using `go
# get` to install some initial tools).
docker run \
    --rm \
    --user=root \
    --volume="${org_name}.${proj_name}.tmp_cache":/tmp/cache \
    --volume="${org_name}.${proj_name}.pkg_cache":/go/pkg \
    --volume="${org_name}.${proj_name}.claude":/home/hostuser/.claude \
    --volume="${org_name}.python_download_cache":/var/cache/uv \
    "$claude_img_name:latest" \
    chmod \
        --recursive \
        0777 \
        /tmp/cache \
        /go/pkg \
        /var/cache/uv \
        /home/hostuser/.claude

# See `scripts/docker_hostpath.sh` for details on `DOCKER_MOUNT_SRC` and
# `DOCKER_MOUNT_TGT`.
DOCKER_MOUNT_SRC="$(bash ~/scripts/docker_hostpath.sh "$proj_root")"
DOCKER_MOUNT_TGT="/go/src/github.com/$org_name/$proj_name"
DOCKER_MOUNT_TGT="/proj"

set -x

# We run the build as the local user (`id --user` and `id --group`) by default
# so that files will be created on the local filesystem with the correct
# permissions.
#
# We use `--init` so that the signals sent by commands like `docker stop` are
# handled as expected, which can be useful when cancelling worflows running
# in build pipelines and allow for faster termination of such processes.
#
# `XDG_CACHE_HOME` is used by Go to determine where the build cache should be.
exec docker run \
        $docker_flags \
        \
        --interactive \
        --tty \
        --network=host \
        --volume=$(bash "$HOME/scripts/docker_hostpath.sh" "$SSH_AUTH_SOCK"):/ssh_agent \
        --env=SSH_AUTH_SOCK=/ssh_agent \
        --volume="$HOME/.ssh/known_hosts":/home/hostuser/.ssh/known_hosts:ro \
        \
        --user="$(id --user):$(id --group)" \
        --rm \
        --init \
        --env=GO111MODULE=on \
        --env=XDG_CACHE_HOME=/tmp/cache \
        --volume="${org_name}.${proj_name}.tmp_cache":/tmp/cache \
        --volume="${org_name}.${proj_name}.pkg_cache":/go/pkg \
        --volume="$HOME/.claude":/home/hostuser/.claude \
        \
        --volume="$HOME":/host_home:ro \
        --volume=/:/host_root:ro \
        \
        --volume="${org_name}.python_download_cache":/var/cache/uv \
        \
        --volume="$DOCKER_MOUNT_SRC":"$DOCKER_MOUNT_TGT" \
        --workdir="$DOCKER_MOUNT_TGT" \
        --group-add="$host_docker_group_id" \
        --volume=/var/run/docker.sock:/var/run/docker.sock \
        --env=DOCKER_MOUNT_SRC="$DOCKER_MOUNT_SRC" \
        --env=DOCKER_MOUNT_TGT="$DOCKER_MOUNT_TGT" \
        "$claude_img_name:latest" \
        bash
