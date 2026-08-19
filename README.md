# DFA - Uni project

Project for my computational theory class at UNITEC, made in [zig](https://ziglang.org/download/) 0.16.0

## Input file defintion

The program will take a .dnf file, which is just a plain text that defines the
DNF with the next structure:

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
