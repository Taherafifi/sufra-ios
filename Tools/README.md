# Tools

There is no Swift toolchain on this machine: everything here is a stand-in for a compiler pass that
cost a CI cycle when it was missing. Each script exits non-zero when it finds something, and each
one was proved by injecting the mistake it exists to catch and watching it fire.

Run all of them before pushing:

```
python3 Tools/row_check.py
python3 Tools/model_check.py
python3 Tools/member_check.py
python3 Tools/view_check.py
python3 Tools/binding_check.py
python3 Tools/call_check.py
python3 Tools/init_check.py
python3 Tools/foreach_check.py
```

| script | what it catches |
| --- | --- |
| `row_check.py` | a view expression with more than one closure lookup or two ternaries: the "unable to type-check this expression in reasonable time" class |
| `model_check.py` | a member the type does not declare (`meal.per`), a constant that was never added, and a bare field used without its value (`once` inside `summary(_:)`) |
| `member_check.py` | a member the test target uses that the model does not have |
| `view_check.py` | a `@State` or helper used where it is not declared |
| `binding_check.py` | a `$binding` whose value is not in scope |
| `call_check.py` | a call whose argument labels do not match the declaration |
| `init_check.py` | an initialiser called with its arguments out of order (`DateComponents`, `PhotosPicker`) |
| `foreach_check.py` | a `ForEach` whose identity does not match its content |

## The rule these do not replace

The checkers are heuristics; the models are the truth and they are in the repo. Before reporting a
head, for every file touched:

1. open the model each type comes from and confirm every member used exists on it;
2. confirm every function's parameter labels against its declaration;
3. confirm every `DateComponents`, `PhotosPicker`, `ForEach` and share-sheet call against its
   initialiser;
4. never relax an assertion or delete a test to get green.
