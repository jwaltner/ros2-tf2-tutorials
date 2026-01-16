##
# Baseline of this dockerfile is from automaticaddison
# updated with gemini
#
# docker build -t myros:jazzy-tf2-dev -f docker/myros-jazzy-tf2-dev.dockerfile .
##

# Set the ROS distribution as an argument, defaulting to 'jazzy'
ARG ROS_DISTRO=jazzy

# The base image comes from the official ROS repository hosted on Docker Hub
# You can find available ROS images here: https://hub.docker.com/_/ros/tags
# We're using the ros-base image which includes core ROS 2 packages
# with additional development packages suggested from automatic addison
FROM myros:${ROS_DISTRO}-ros-base-dev

# Set the default shell to bash for RUN commands
# This ensures all RUN commands use bash instead of sh
SHELL ["/bin/bash", "-c"]

# Add apt packages for tf2
RUN apt-get update && \
    apt-get install -y ros-${ROS_DISTRO}-rviz2 \
    ros-${ROS_DISTRO}-turtle-tf2-py \
    ros-${ROS_DISTRO}-tf2-ros \
    ros-${ROS_DISTRO}-tf2-tools \
    ros-${ROS_DISTRO}-turtlesim

# ENTRYPOINT and CMD retained from previous dockerfile.
