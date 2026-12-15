function ssh-key-create
    # Usage: ssh-key-create <name> [comment]

    if test (count $argv) -lt 1
        echo "Usage: ssh-key-create <name> [comment]"
        return 1
    end

    set -lx SSH_KEY_NAME $argv[1]
    set -q argv[2]; and set -lx SSH_KEY_COMMENT $argv[2]
    nu --config $HOME/.config/nushell/config.nu \
        -c 'ssh-key-create $env.SSH_KEY_NAME $env.SSH_KEY_COMMENT?'
end
