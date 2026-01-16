#!/bin/bash

##
# hybrid entrypoint.sh between automatic addison's original and gemini's suggestions.
#
# FIX: Uses a simplified user-switching block with robust variable escaping 
#      by using single quotes ('...') for the main gosu execution block.
# ====================================================================================================

# Define a default user for execution
DEV_USER="developer"
ROS_DISTRO="jazzy"     # TODO: make this more general
# CRITICAL CHANGE 1: Use a workspace path that is mounted/accessible to the non-root user.
ROS_WS="/workspace" 

# The command passed to the script (e.g., /bin/bash -c "tail -f /dev/null" or "bash")
COMMAND="$@"

# Function to set up the ROS environment and build (runs as the execution user or root)
ros_setup_and_build() {
    # 1. Standard ROS Environment Setup
    echo "Running ROS environment setup and build..."
    
    # Creates required temp directory for GUI applications
    export XDG_RUNTIME_DIR="/tmp/runtime-$(id -un)"
    mkdir -p $XDG_RUNTIME_DIR
    chmod 700 $XDG_RUNTIME_DIR

    # ROS_DOMAIN_ID logic
    # CRITICAL FIX: The logic ensures the directory and file are created BEFORE reading.
    ROS_DOMAIN_ID_DIR="/tmp/ros2_shared"
    ROS_DOMAIN_ID_FILE="$ROS_DOMAIN_ID_DIR/ros_domain_id.txt"
    
    # Must create the directory first.
    mkdir -p $ROS_DOMAIN_ID_DIR 

    if [ ! -f "$ROS_DOMAIN_ID_FILE" ]; then
        echo "0" > "$ROS_DOMAIN_ID_FILE"
    fi
    export ROS_DOMAIN_ID=$(cat "$ROS_DOMAIN_ID_FILE")

    # 2. Source and Build
    source /opt/ros/$ROS_DISTRO/setup.bash
    
    # Check if a workspace exists before trying to build
    if [ -d "$ROS_WS" ]; then
        echo "ROS workspace directory found at $ROS_WS. Attempting build..."
        cd $ROS_WS
        colcon build --symlink-install 
        
        # Source the newly built workspace setup
        source install/setup.bash 
        cd ~
    else
        echo "Warning: ROS workspace directory $ROS_WS not found. Skipping build."
    fi

    # 3. Execute the final command
    exec "$@"
}


# --- USER SWITCHING LOGIC (Using Simple Execution for Root) ---

if [ -n "$LOCAL_UID" ] && [ -n "$LOCAL_GID" ] && [ "$LOCAL_UID" != "0" ]; then
    echo "Entrypoint: Switching to user with UID: $LOCAL_UID and GID: $LOCAL_GID"
    
    # Create group and user
    groupadd -g "$LOCAL_GID" "$DEV_USER" 2>/dev/null || true
    useradd -l -u "$LOCAL_UID" -g "$LOCAL_GID" -o -m -s /bin/bash "$DEV_USER" 2>/dev/null || true

    echo "Entrypoint: Executing setup and command as $DEV_USER: $COMMAND"
    
    # NEW FIX: Use gosu to execute the /bin/bash process, exporting variables, 
    # and then executing the function defined above. 
    # We use single quotes to prevent variable expansion by the root shell.
    # We use temporary files to pass the function body and arguments.
    
    # 1. Export the function body to a temporary script
    TEMP_SCRIPT_PATH="/tmp/setup_script_$$.sh"
    # The 'declare -f' command extracts the function's definition
    declare -f ros_setup_and_build > "$TEMP_SCRIPT_PATH"
    
    # 2. Add function call and arguments to the end of the script
    echo "ros_setup_and_build $COMMAND" >> "$TEMP_SCRIPT_PATH"
    
    # 3. Ensure the script is executable by the target user
    chmod +x "$TEMP_SCRIPT_PATH"

    # 4. Execute the temporary script using gosu
    # We must explicitly pass the core environment variables that are needed by the function
    # but that cannot be easily exported across the gosu boundary (like ROS_DISTRO and ROS_WS).
    exec gosu "$LOCAL_UID":"$LOCAL_GID" /bin/bash -c "
        export ROS_DISTRO='$ROS_DISTRO'
        export ROS_WS='$ROS_WS'
        $TEMP_SCRIPT_PATH
        rm -f $TEMP_SCRIPT_PATH
    "
    
else
    # Execute as root (no user switching needed)
    echo "Entrypoint: Executing setup and command as root (UID 0): $COMMAND"
    # Execute the function directly
    ros_setup_and_build $COMMAND
fi
