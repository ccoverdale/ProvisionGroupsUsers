#!/bin/bash

echo "=============================================="
echo "  DevSecOps Local Account Provisioning Tool   "
echo "=============================================="
echo ""

# ---------------------------------------------------------
# STEP 1: GROUP & SHARED DIRECTORY CREATION LOOP
# ---------------------------------------------------------
read -p "Do you want to create a group? (y/n): " create_group

while [[ "$create_group" =~ ^[Yy]$ ]]; do
    read -p "Enter the group name: " group_name
    
    # Idempotency check: Does the group already exist?
    if getent group "$group_name" > /dev/null 2>&1; then
        echo "[!] Group '$group_name' already exists."
    else
        sudo groupadd "$group_name"
        echo "[+] Group '$group_name' successfully created."
    fi

    # --- SHARED DIRECTORY PROVISIONING (SGID & LEAST PRIVILEGE) ---
    echo ""
    read -p "Does '$group_name' need a shared directory for team collaboration? (y/n): " needs_shared_dir
    
    if [[ "$needs_shared_dir" =~ ^[Yy]$ ]]; then
        read -p "Enter the absolute path for the directory (e.g., /shared/$group_name): " shared_dir
        
        # Create the directory structure idempotently (-p creates parent dirs if missing)
        sudo mkdir -p "$shared_dir"
        
        # Assign group ownership to the newly created group
        sudo chown :"$group_name" "$shared_dir"
        
        # Apply SGID (2), Owner none (0), Group rwx (7), Others none (0)
        sudo chmod 2070 "$shared_dir"
        
        echo "[+] Directory '$shared_dir' created and locked down."
        echo "    -> Group Ownership: $group_name"
        echo "    -> Permissions: 2070 (SGID Active, Zero-Trust for Others)"
    fi
    # --------------------------------------------

    # Prompt to continue the loop
    echo ""
    read -p "Do you want to create another group? (y/n): " create_group
done

echo ""
echo "Moving on to user creation..."
echo "----------------------------------------------"
echo ""

# ---------------------------------------------------------
# STEP 2: USER CREATION LOOP
# ---------------------------------------------------------
read -p "Do you want to create a user? (y/n): " create_user

while [[ "$create_user" =~ ^[Yy]$ ]]; do
    read -p "Enter user account name (e.g., jsmith): " username
    
    # Idempotency check: Does the user already exist?
    if id "$username" >/dev/null 2>&1; then
        echo "[!] User '$username' already exists. Skipping creation."
    else
        # Gather remaining user details
        read -p "Enter user display name (e.g., John Smith): " display_name
        read -p "Enter secondary groups (comma-separated, no spaces. Leave blank if none): " secondary_groups
        read -p "Does this user need sudo access? (y/n): " needs_sudo
        
        # Build the base useradd command
        useradd_cmd="sudo useradd -m -s /bin/bash -c \"$display_name\""
        
        # Append secondary groups if provided
        if [[ -n "$secondary_groups" ]]; then
            useradd_cmd="$useradd_cmd -G $secondary_groups"
        fi
        
        # Execute the command
        eval $useradd_cmd "$username"
        echo "[+] User '$username' created with home directory."
        
        # Process Sudo Access
        if [[ "$needs_sudo" =~ ^[Yy]$ ]]; then
            sudo usermod -aG sudo "$username"
            echo "[+] Sudo access granted to '$username'."
        fi

        # Process Password and Expiration
        read -s -p "Enter a temporary password for $username: " temp_passwd
        echo "" # Add a newline after silent password input
        
        # chpasswd securely applies the password via standard input
        echo "$username:$temp_passwd" | sudo chpasswd
        
        # Expire the password to force a change on next login
        sudo passwd --expire "$username" > /dev/null 2>&1
        echo "[+] Temporary password set and expired. User must reset upon first login."
    fi

    # Prompt to continue the loop
    echo ""
    read -p "Do you want to create another user account? (y/n): " create_user
done

echo ""
echo "=============================================="
echo "      Provisioning Complete. Exiting...       "
echo "=============================================="
