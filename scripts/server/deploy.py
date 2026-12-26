#!/usr/bin/env python3
"""Deploy the committed configuration on the Linux server."""

import subprocess
from pathlib import Path

from _onepassword import authenticate
from _settings import compose_settings, first_run_settings
from storage import check_storage

# =============================================================================
# MARK: Deploy services
# =============================================================================


def main() -> None:
    """Preflight storage and secrets before starting Docker or changing services."""

    # Compose records the checkout as its working directory.
    if Path.cwd() != Path.home().resolve() / "homelab":
        raise RuntimeError("Run homelab deploy from the host")

    projects = {
        file.parent: _op_command(file.parent)
        for file in sorted(Path("docker").glob("*/compose.yaml"))
        if not file.parent.name.startswith(".")
    }
    if not projects:
        raise RuntimeError("No Compose projects to deploy")

    # Resolve every project's references before changing the first service.
    env = authenticate(projects)

    # Provision with the login environment. Only op receives the account token.
    subprocess.run(["sh", "scripts/server/init_storage.sh"], check=True)

    # Only deployment creates missing media folders on the verified disk.
    media = check_storage(prepare=True)
    env.update(compose_settings(media))

    subprocess.run(["sh", "scripts/server/init_docker.sh"], check=True)
    subprocess.run(["sh", "scripts/server/init_samba.sh"], check=True)

    for project, op in projects.items():
        print(f"Deploying {project.name}...", flush=True)

        # Strip the account token and let each Compose file select its own project name.
        command = [
            *op,
            "--",
            "env",
            "-u",
            "OP_SERVICE_ACCOUNT_TOKEN",
            "-u",
            "COMPOSE_PROJECT_NAME",
            "docker",
            "compose",
            "--file",
            "compose.yaml",
        ]

        # Pull published images first. Local builds refresh their own base images.
        subprocess.run(
            [*command, "pull", "--ignore-buildable", "--policy", "always"],
            cwd=project,
            env=env,
            check=True,
        )
        subprocess.run([*command, "build"], cwd=project, env=env, check=True)

        # Request short-lived first-run credentials only after the images are ready.
        subprocess.run(
            [*command, "up", "-d", "--no-build"],
            cwd=project,
            env=env | first_run_settings(project),
            check=True,
        )


# =============================================================================
# MARK: Project credentials
# =============================================================================


def _op_command(project: Path) -> list[str]:
    """Build one command for both the access check and the project deployment."""
    command = ["op", "run"]
    if (project / "secrets.env").is_file():
        command.extend(["--env-file=secrets.env"])

    # Preserve file order so later Environments can override earlier values.
    for line in (project / "env.txt").read_text().splitlines():
        item = line.strip()
        if item and not item.startswith("#"):
            command.extend(["--environment", item])
    return command


if __name__ == "__main__":
    main()
