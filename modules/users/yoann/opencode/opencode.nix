_: {
  den.aspects.yoann.homeManager = {
    config,
    lib,
    pkgs,
    flakePath,
    ...
  }: let
    link = path: config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/${path}";
  in {
    programs.opencode = {
      enable = true;
      package = pkgs.unstable.opencode;
      enableMcpIntegration = true;
      settings = {
        mcp =
          lib.mapAttrs (_: command: {
            type = "local";
            command = [command];
          })
          config.ai.authenticatedMcpServers;
        # Writes go through yoann's tokens, so they need approval; reads do not.
        # Put read exceptions last: the last match wins (https://opencode.ai/v2/docs/permissions).
        # Use exact names: mark_notification_read changes state.
        permissions =
          map (action: {
            inherit action;
            resource = "*";
            effect = "ask";
          }) ["forgejo_*" "github_*"]
          ++ map (action: {
            inherit action;
            resource = "*";
            effect = "allow";
          }) [
            "forgejo_check_notifications"
            "forgejo_check_org_membership"
            "forgejo_download_comment_attachment"
            "forgejo_download_issue_attachment"
            "forgejo_download_release_attachment"
            "forgejo_get_action_artifact"
            "forgejo_get_action_job_logs"
            "forgejo_get_branch_protection"
            "forgejo_get_comment_attachment"
            "forgejo_get_commit_statuses"
            "forgejo_get_file_content"
            "forgejo_get_forgejo_mcp_server_version"
            "forgejo_get_issue_attachment"
            "forgejo_get_issue_by_index"
            "forgejo_get_issue_comment"
            "forgejo_get_latest_release"
            "forgejo_get_my_user_info"
            "forgejo_get_notification_thread"
            "forgejo_get_org"
            "forgejo_get_org_label"
            "forgejo_get_package"
            "forgejo_get_pull_request_by_index"
            "forgejo_get_pull_request_diff"
            "forgejo_get_pull_review"
            "forgejo_get_release_attachment"
            "forgejo_get_release_by_id"
            "forgejo_get_release_by_tag"
            "forgejo_get_repo"
            "forgejo_get_repo_hook"
            "forgejo_get_repo_label"
            "forgejo_get_repo_tree"
            "forgejo_get_wiki_page"
            "forgejo_get_wiki_revisions"
            "forgejo_get_workflow_run"
            "forgejo_list_action_run_artifacts"
            "forgejo_list_action_run_jobs"
            "forgejo_list_branch_protections"
            "forgejo_list_branches"
            "forgejo_list_comment_attachments"
            "forgejo_list_issue_attachments"
            "forgejo_list_issue_comments"
            "forgejo_list_issue_dependencies"
            "forgejo_list_issue_dependents"
            "forgejo_list_issue_tracked_times"
            "forgejo_list_my_orgs"
            "forgejo_list_my_repos"
            "forgejo_list_my_stopwatches"
            "forgejo_list_my_tracked_times"
            "forgejo_list_org_action_secrets"
            "forgejo_list_org_labels"
            "forgejo_list_org_members"
            "forgejo_list_org_teams"
            "forgejo_list_package_files"
            "forgejo_list_packages"
            "forgejo_list_pull_request_files"
            "forgejo_list_pull_review_comments"
            "forgejo_list_pull_reviews"
            "forgejo_list_release_attachments"
            "forgejo_list_releases"
            "forgejo_list_repo_action_secrets"
            "forgejo_list_repo_commits"
            "forgejo_list_repo_contents"
            "forgejo_list_repo_hooks"
            "forgejo_list_repo_issues"
            "forgejo_list_repo_labels"
            "forgejo_list_repo_milestones"
            "forgejo_list_repo_notifications"
            "forgejo_list_repo_pull_requests"
            "forgejo_list_repo_topics"
            "forgejo_list_repo_tracked_times"
            "forgejo_list_user_orgs"
            "forgejo_list_wiki_pages"
            "forgejo_list_workflow_runs"
            "forgejo_search_issues"
            "forgejo_search_org_teams"
            "forgejo_search_repos"
            "forgejo_search_users"

            "github_get_commit"
            "github_get_file_contents"
            "github_get_label"
            "github_get_latest_release"
            "github_get_me"
            "github_get_release_by_tag"
            "github_get_tag"
            "github_get_team_members"
            "github_get_teams"
            "github_issue_read"
            "github_list_branches"
            "github_list_commits"
            "github_list_issue_fields"
            "github_list_issue_types"
            "github_list_issues"
            "github_list_pull_requests"
            "github_list_releases"
            "github_list_repository_collaborators"
            "github_list_tags"
            "github_pull_request_read"
            "github_search_code"
            "github_search_commits"
            "github_search_issues"
            "github_search_pull_requests"
            "github_search_repositories"
            "github_search_users"
            "github_ui_get"
          ];
      };
      # OpenCode 2 reads the theme from cli.json, not tui.json: https://opencode.ai/v2/docs/themes
      cli.theme = {
        name = "system";
        mode = "system";
      };
    };

    # Out of store, editable without a rebuild. Personal skills need no link:
    # opencode also reads ~/.claude/skills (https://opencode.ai/v2/docs/skills).
    xdg.configFile = {
      "opencode/AGENTS.md".source = link "agent-layer/AGENTS.md";
      "opencode/agents".source = link "opencode/agents";
      "opencode/plugins".source = link "opencode/plugins";
    };
  };
}
