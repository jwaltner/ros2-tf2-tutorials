## ROS2 TF2 Tutorials in Jazzy

https://docs.ros.org/en/jazzy/Tutorials/Intermediate/Tf2/Introduction-To-Tf2.html

## Using the development container

Build the development container:

```bash
# assumes you are in this base project directory.
cd docker
chmod +x build.sh
./docker/build.sh
# if it does not already exist, make a workspaces directory on the host to house
# the workspaces which will be individually mounted in inside the container.
mkdir -p ~/workspaces
```

Run the development container.  Note privelaged access and `--network host` is used which is not secure, but OK for development, lab networks, and isolated networks on a robot.  Local security requirements may want stricter containment and not allow host networking in an acedemic research or corporate environment.  The assumption here is that the user has root access to the host machine and such production/enterprise considerations are out of scope for these tutorials.

The assumption in the following is that the `tf2-tutorials` workspace is inside the workspaces directory.

```bash
# enable x11 window connections with the host only with docker. This is more secure than
# `xhost +` which opens up security on the host too broadly to anyone on the network.
xhost +local:docker

# start the tf2 development docker container in the `terminator` app or similar.
# the /dev enables the container to see the devices on the host (usb cameras and the like)
# need to set the development user local uid and gid so we don't run into permissions issues.
# Note that we mount an individual workspace to the /workspace directory inside the container.
# Mounting a single workspace is important since the `entrypoint.sh` script automatically 
# does `colcon build` when the container is entered to build the workspace and make sure it is 
# ready to be used.
docker run -it --rm --name tf2-test-container \
  --ipc host \
  --network host \
  --privileged \
  -e DISPLAY \
  -e XAUTHORITY=/tmp/.Xauthority \
  -v $HOME/.Xauthority:/tmp/.Xauthority \
  -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
  -v /dev:/dev \
  -v ~/workspaces/tf2-tutorials:/workspace:rw \
  -e LOCAL_UID=$(id -u) \
  -e LOCAL_GID=$(id -g) \
  myros:jazzy-tf2-dev bash

# open up additional panes in terminator as needed.
# CTRL-SHIFT-o split pane horizontally and open new pane underneath current pane
# CTRL-SHIFT-e split pane vertically and open new pane to the right
# CTRL-SHIFT-w close the current pane
# CTRL-SHIFT-t open a new tab
```

In the following, any `ros2` command is assumed to be executed inside the `tf2-test-container` container that we launched.

To properly `exec` inside the `tf2-test-container`, we will need to run from the non-root user which is passed into the container when the `docker run...` command is executed.  When `docker run...` is performed, the `entrypoint.sh` script which was saved into the docker image during build into `/root/entrypoint.sh` will be executued and switches the user to the non-root user so permissions between the user who launches the docker container and the user who runs the `docker exec -it -u $(id -u)...` are the same so that there are no issues with file permissions being propogated to the host.

One way to satisfy these needs is to:
* exec with the non-root logged in user (same user who launched the container).
* source the container's ros2 `setup.bash`
* source the `setup.bash` inside the workspace.
* `exec bash` so that you are presented with a terminal.
```bash
docker exec -it -u $(id -u) tf2-test-container /bin/bash -c "
    source /opt/ros/jazzy/setup.bash; 
    [ -f /workspace/install/setup.bash ] && source /workspace/install/setup.bash; 
    exec bash
"
```

Alternately, we can define an alias as such in our host `~/.bashrc`.
```bash
# add to ~/.bashrc
alias tf2-dev-exec='docker exec -it -u $(id -u) tf2-test-container /bin/bash -c "source /opt/ros/jazzy/setup.bash; [ -f /workspace/install/setup.bash ] && source /workspace/install/setup.bash; exec bash"'
```

Alternately, we can define a shell function in our host `~/.bashrc`
```bash
# add to ~/.bashrc
# Function to exec into the running ROS 2 Docker container
# It switches to the host's UID and sources the ROS 2 environment.
# Usage: `tf2-dev-exec <container-name>`
tf2-dev-exec() {
  # Capture the first argument or default to 'tf2-test-container'
  local CONTAINER_NAME="${1:-tf2-test-container}"

  # The setup command that will run inside the container
  local SETUP_COMMAND='
    # 1. Source the base ROS 2 distribution
    source /opt/ros/jazzy/setup.bash;

    # 2. Source the built workspace (if it exists)
    if [ -f /workspace/install/setup.bash ]; then
      source /workspace/install/setup.bash;
    fi

    # 3. Start a new interactive bash session
    exec bash
  '

  # Execute the docker command
  docker exec -it \
    -u "$(id -u)" \
    "${CONTAINER_NAME}" \
    /bin/bash -c "${SETUP_COMMAND}"
}

# Optionally, add this below the above definition to enable autocomplete with running containers
# Register the completion function for your custom command
complete -F _docker_running_containers tf2-dev-exec

_docker_running_containers() {
    local cur=${COMP_WORDS[COMP_CWORD]}
    
    # Generate list of names specifically from RUNNING containers
    local running_containers=$(docker ps --filter "status=running" --format '{{.Names}}')
    
    # Provide the list to the bash completion engine
    COMPREPLY=( $(compgen -W "${running_containers}" -- "$cur") )
}
```

Either the `alias` or the shell function method works and are both called as so:
```bash
# exec into the container as so since `tf2-dev-exec` is now an alias
tf2-dev-exec
```

## TF2 Jazzy Familiarization

Reference tutorials for tf2 tutorials are here:

https://docs.ros.org/en/jazzy/Tutorials/Intermediate/Tf2/Introduction-To-Tf2.html

To run:
* startup the `tf2-test-container` as shown above.
* open up new terminal panes as required for the following commands.
* note that the `ros:jazzy-tf2-dev` container has the required installs for this demo.

```bash
# launch the demo turtlesim:
ros2 launch turtle_tf2_py turtle_tf2_demo.launch.py
```

In another terminal
```bash
# exec into the container using the alias or the function to ensure both setup.bash 
# scripts are sourced inside the bash shell after entering the container.
tf2-dev-exec

# run the turtle teleop
# arrow keys move your turtle, the other turtle chases you
ros2 run turtlesim turtle_teleop_key
```

In another terminal 
```bash
# exec into the container
tf2-dev-exec

# make a directory if it doesn't exist
mkdir -p /workspace/pdfs
cd /workspace/pdfs

# create a pdf graph of the frames of reference active in the current scene
ros2 run tf2_tools view_frames

# start echoing the transformation from one frame of reference to another.
# if you want to echo all of these transforms, then they will need to be done in 
# different terminal windows.  Observe the output from world to turtle1 to understand
# the transforms in rotation and position w.r.t. the world origin in lower left corner
# of the TurtleSim window.
#
# ros2 run tf2_ros tf2_echo [source_frame] [target_frame]
ros2 run tf2_ros tf2_echo world turtle1
ros2 run tf2_ros tf2_echo world turtle2
ros2 run tf2_ros tf2_echo turtle2 turtle1 # note that the user controls turtle1

# Example output from world to turtle1 with turtle1 at x=9.1, y=5.1, 
# and rotated 45 deg counterclockwise about z-axis
#
# At time 1764536058.461400241
# - Translation: [9.131, 5.063, 0.000]
# - Rotation: in Quaternion (xyzw) [0.000, 0.000, 0.380, 0.925]
# - Rotation: in RPY (radian) [0.000, -0.000, 0.779]
# - Rotation: in RPY (degree) [0.000, -0.000, 44.644]
# - Matrix:
#   0.711 -0.703  0.000  9.131
#   0.703  0.711  0.000  5.063
#   0.000  0.000  1.000  0.000
#   0.000  0.000  0.000  1.000
```

Note in general the euler rotation matrix about z axis is as follows:
```text
cos(theta) -sin(theta)  0
sin(theta)  cos(theta)  0
0           0           1
```

Use Rviz to observe the changes in the frames as you move the turtles.  The following uses a pre-defined rviz config file using the `-d` option
```bash
ros2 run rviz2 rviz2 -d $(ros2 pkg prefix --share turtle_tf2_py)/rviz/turtle_rviz.rviz
```

## Make the tutorial directory a ROS workspace

Make a workspace as shown here: https://docs.ros.org/en/jazzy/Tutorials/Beginner-Client-Libraries/Creating-A-Workspace/Creating-A-Workspace.html

```bash
# inside the container
cd /workspace

# build to create the `build install log` directories.  you will need to create the `src` directory
colcon build

# create the src directory
mkdir -p /workspace/src
cd /workspace/src

# create a ROS package skeleton layout for the tf2 tutorial
ros2 pkg create --build-type ament_python --license Apache-2.0 -- learning_tf2_py

# download the tutorial file into our python package directory.
cd learning_tf2_py/learning_tf2_py
wget https://raw.githubusercontent.com/ros/geometry_tutorials/jazzy/turtle_tf2_py/turtle_tf2_py/static_turtle_tf2_broadcaster.py
```

Follow the tutorial.  Notably, after creating the python node, you will need to:
* Update `package.xml` with the `<exec_depend />` python dependencies.
* Add an entrypoint to `setup.py` under the `'console_scripts':` section so that the node can be found by `ros2 run`.
* Install any dependencies with `rosdep install -i --from-path src --rosdistro jazzy -y`
* Build the package `colcon build --packages-select learning_tf2_py`.
* Source the setup files after building `source install/setup.bash` or `. install/setup.bash`.

## TODO:

Review the ROS Extentions available for VSCode since the microsoft one is deprecated.
