function ssh-key-get
    # Usage: ssh-key-get <name>

    if test (count $argv) -lt 1
        echo "Usage: ssh-key-get <name>"
        return 1
    end

    set -lx SSH_KEY_NAME $argv[1]
    nu --config $HOME/.config/nushell/config.nu -c 'ssh-key-get $env.SSH_KEY_NAME'
end
