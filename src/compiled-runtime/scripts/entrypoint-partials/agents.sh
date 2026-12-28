ships_agents() {
   declare -F claude_init > /dev/null
}

prepare_agents() {
   ships_agents || return 0
   claude_init
   cleanup_playwright_locks
}

supervisor_add_agents() {
   ships_agents || return 0
   supervisor_add_playwright_mcp
   supervisor_add_agent_chat_if_enabled
}

wait_for_agents() {
   ships_agents || return 0
   wait_for_playwright_mcp
}
