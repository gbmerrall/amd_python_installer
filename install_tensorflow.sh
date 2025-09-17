#!/bin/bash

get_gpu_architecture() {
  rocm_agent_enumerator | head -1
}

install_from_src() {

    pip3 install --break-system-packages --upgrade \
      keras_preprocessing setuptools keras_applications jupyter 
    cd /build
    git clone --recursive https://github.com/ROCmSoftwarePlatform/tensorflow-upstream.git
    cd tensorflow-upstream

    # check bazel version and install
    apt install -y bazel-`head -1 .bazelversion`
    bazel clean --expunge

    # get the GPU
    DETECTED_GPU=$(get_gpu_architecture)

    # export items for configure
    export PYTHON_BIN_PATH=/usr/bin/python3
    export PYTHON_LIB_PATH=/usr/lib/python3/dist-packages
    export TF_NEED_CUDA=0
    export TF_NEED_ROCM=1
    export CC_OPT_FLAGS="-march=native -Wno-sign-compare"
    export TF_NEED_CLANG=1
    export TF_DOWNLOAD_CLANG=0
    export CLANG_COMPILER_PATH=/opt/rocm/lib/llvm/bin/clang
    export TF_ROCM_AMDGPU_TARGETS=$DETECTED_GPU
    export TF_SET_ANDROID_WORKSPACE=0
    export HIP_PLATFORM=amd

    # run configure
    python configure.py
    # build
    bazel build //tensorflow/tools/pip_package:wheel \
    --repo_env=USE_PYWRAP_RULES=1 \
    --repo_env=WHEEL_NAME=tensorflow \
    --config=rocm_clang_official \
    --jobs=$(nproc --ignore=1)

    cp bazel-bin/tensorflow/tools/pip_package/wheel_house/tensorflow*.whl /wheels/
}


# Main execution logic

# set rocm docker default version - check if second parameter is provided, otherwise use default
DOCKER_ROCM_VERSION=${2:-6.4.3}

case "${1:-}" in
    "source")
        echo "Preparing to compile PyTorch from source..."

        # Check if docker image exists
        if ! docker image inspect build-env >/dev/null 2>&1; then
            echo "Docker image 'build-env' not found. Building it now..."
            docker build --build-arg DOCKER_ROCM_VERSION=${DOCKER_ROCM_VERSION} -f Dockerfile.build -t build-env .
            if [ $? -ne 0 ]; then
                echo "Failed to build Docker image"
                exit 1
            fi
        else
            echo "Docker image 'build-env' already exists"
        fi

        # Create wheels directory if it doesn't exist
        mkdir -p ./wheels

        # Run the container to build PyTorch from source
        # Note script looks back on itself calling 'build'
        echo "Starting Docker container to build PyTorch..."
        docker run --rm \
            -v "$(pwd)/wheels:/wheels" \
            -v "$(pwd):/workspace" \
            -w /workspace \
            --device=/dev/kfd \
            --device=/dev/dri \
            --group-add video \
            --group-add render \
            --security-opt seccomp=unconfined             
            build-env \
            ./install_tensorflow.sh build
        ;;
    "build")
        echo "Building PyTorch from source inside Docker container..."
        install_from_src
        ;;
    *)
        echo "Usage: $0 {wheels|source|build}"
        echo "  wheels - Install PyTorch from pre-built wheels"
        echo "  source - Compile PyTorch from source code using Docker"
        echo "  build  - Internal: Build PyTorch inside Docker container"
        exit 1
        ;;
esac