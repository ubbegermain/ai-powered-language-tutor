# AI-Powered Language Tutor

An AI-driven Stacks smart contract project scaffolded with Clarinet. The system models core on-chain data to support language lessons and track learner progress. This repository contains two Clarity contracts designed to be simple, auditable, and focused on the essential features.

## Overview

The project consists of:

- lesson-generator: Stores lesson templates, allows creation/publishing of lessons, and lets learners enroll and submit lesson results.
- progress-tracker: Records learner progress snapshots, aggregates basic statistics per learner, and exposes read-only queries.

No cross-contract calls are used to keep the design minimal and to meet the constraints of the task. Each contract can be deployed independently.

## Features

- Create and manage language lesson templates (title, difficulty, metadata hash)
- Publish lessons and allow learner enrollment
- Submit lesson outcomes per learner (score/completion flags)
- Append-only progress snapshots per learner
- Per-learner query endpoints for basic stats

## Project Structure

- Clarinet.toml: Clarinet configuration
- contracts/: Clarity source files (added on the development branch)
- tests/: Test scaffolding
- settings/: Network configurations for Devnet/Testnet/Mainnet
- package.json: JavaScript tooling for Clarinet/Vitest

## Branching Strategy

- main: Initialization only (Clarinet project files and this README). No contracts are committed on main.
- development: Active development. Contracts and additional docs (e.g., PR-DETAILS.md) are added and iterated here.

## Development

Prerequisites:
- Node.js and npm
- Clarinet (https://docs.hiro.so/clarinet)
- GitHub CLI (gh)

Install dependencies:

- npm install

Run checks:

- clarinet check

## Contracts

- lesson-generator.clar: Handles lessons and learner lesson outcomes.
- progress-tracker.clar: Handles learner progress snapshots and basic stats.

Both are pure Clarity with no cross-contract calls or trait references.

## Security and Simplicity

- Only essential state and functions are included
- Public entrypoints validate user input and ensure safe updates
- Uses principal-based authorization and append-only data patterns where possible

## License

MIT
