# DFA - Uni project

Project for my computational theory class at UNITEC, made in [zig](https://ziglang.org/download/) 0.16.0

A CLI tool that parses DFA definition files, validates them (total & deterministic
transition function), executes strings against the automaton, translates it to a
[Mermaid](https://mermaid.js.org/) state diagram, and computes the union of two
automata via product construction.

## Build & Run

```sh
zig build
```

The binary is placed at `zig-out/bin/DFA`. You can also run it directly with:

```sh
zig build run -- <command> [args]
```

## Input file definition

The program takes a `.dfa` file, which is just plain text defining the DFA with
the next structure:

- Initial State:
```text
-> [Node Label]
```

- Transitions:
```text
[Node Label] -[Transition Item]-> [Node Label]
```

- Final States:
```text
FinalNodes: (
        [Node Label #1],
        [Node Label #2],
        ..., # White spaces don't matter.
        [Node Label #N],
    )
```


Example:
```text
FinalNodes: (q0, q1)

-> q0
q0 - a -> q1
q1 - a -> q1
q0 - b -> q0
q1 - b -> q0
```

## Commands

### parse

```sh
DFA parse <file.dfa> [<output>]
```

Validates the automaton's structure and serializes it to a `.bdfa` binary file
(defaults to `out.bdfa` when no name is given). Validation rejects the automaton
if any of these fail, reporting every offending `(state, symbol)` pair:

- At least one state and one alphabet symbol are defined.
- An initial state exists.
- The transition function is **complete**: every state has a transition for
  every alphabet symbol.
- The transition function is **deterministic**: no `(state, symbol)` pair maps
  to more than one target state.

All other commands operate on `.bdfa` files produced by `parse`.

### print

```sh
DFA print <file.bdfa>
```

Reads a `.bdfa` file and dumps its contents: states, alphabet, initial node,
final nodes and transition table.

### translate

```sh
DFA translate <file.bdfa> [<output>]
```

Converts a `.bdfa` automaton into a Mermaid `StateDiagram`, written to `<output>`
(defaults to `diagram.mmd`).

### execute

```sh
DFA execute <file.bdfa> [<string> | -f <input file>]
```

Evaluates an input string over the automaton, logging the traversal step by step
plus the final accept/reject verdict. With `-f`, the string is read from a file
instead of the command line.

### join

```sh
DFA join <file.bdfa 1> <file.bdfa 2> [<output>]
```

Performs the UNION operation between two automatons using product construction:
states become pairs `(qa, qb)`, transitions advance both machines simultaneously,
and a pair is accepting if either component accepts. Both `.bdfa` files must
share the same alphabet — otherwise the operation fails listing exactly which
symbols differ. The result is saved as a new `.bdfa` (defaults to `union.bdfa`).

## Example workflow

Using the sample automata in [`dfas/`](dfas/):

```sh
# Compile the .dfa definitions into .bdfa files
DFA parse dfas/test_a.dfa a.bdfa
DFA parse dfas/test_b.dfa b.bdfa

# Run the string "101" through it, step by step
DFA execute a.bdfa 101

# ... or read the string from a file
DFA execute a.bdfa -f input.txt

# Union of both sample automata into union.bdfa
DFA join a.bdfa b.bdfa

# Export to a Mermaid diagram
DFA translate union.bdfa diagram.mmd
```
