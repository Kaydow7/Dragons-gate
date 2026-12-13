#!/usr/bin/env python3
# ================================================================
# Title: lua51_check.py
# Purpose: Parse Lua 5.1 source for syntax errors and list global reads/writes.
# Author: Claude (for Kaydow7), Dragon's Gate Mudlet project
# Notes: Static check only; it does not run Lua. Usage: lua51_check.py <file.lua> [allowed-globals.txt]
#        Exit codes: 0 parse OK and no unexpected globals, 1 otherwise.
# ================================================================
# [PSEUDO] BEGIN PROGRAM
"""Minimal Lua 5.1 recursive-descent parser with scope tracking."""

import re
import sys

KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in",
            "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while"}
SYMBOLS = ["...", "..", "==", "~=", "<=", ">=", "+", "-", "*", "/", "%", "^", "#", "<", ">", "=",
           "(", ")", "{", "}", "[", "]", ";", ":", ",", "."]
BINARY_PRIORITY = {"or": (1, 1), "and": (2, 2), "<": (3, 3), ">": (3, 3), "<=": (3, 3), ">=": (3, 3),
                   "~=": (3, 3), "==": (3, 3), "..": (5, 4), "+": (6, 6), "-": (6, 6), "*": (7, 7),
                   "/": (7, 7), "%": (7, 7), "^": (10, 9)}
UNARY_PRIORITY = 8


class LuaSyntaxError(Exception):
    """Raised with a line number when the source is not valid Lua 5.1."""


def tokenize(source):
    """Return a list of (kind, value, line) tokens."""
    tokens, position, line = [], 0, 1
    numberPattern = re.compile(r"0[xX][0-9a-fA-F]+|(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?")
    namePattern = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
    while position < len(source):
        char = source[position]
        if char == "\n":
            line += 1; position += 1; continue
        if char in " \t\r":
            position += 1; continue
        if source.startswith("--", position):
            longMatch = re.match(r"--\[(=*)\[", source[position:])
            if longMatch:
                closer = "]" + longMatch.group(1) + "]"
                end = source.find(closer, position)
                if end < 0:
                    raise LuaSyntaxError(f"line {line}: unfinished long comment")
                line += source.count("\n", position, end); position = end + len(closer)
            else:
                end = source.find("\n", position)
                position = len(source) if end < 0 else end
            continue
        longMatch = re.match(r"\[(=*)\[", source[position:])
        if longMatch:
            closer = "]" + longMatch.group(1) + "]"
            end = source.find(closer, position)
            if end < 0:
                raise LuaSyntaxError(f"line {line}: unfinished long string")
            tokens.append(("string", source[position:end + len(closer)], line))
            line += source.count("\n", position, end); position = end + len(closer); continue
        if char in "\"'":
            end = position + 1
            while True:
                if end >= len(source) or source[end] == "\n":
                    raise LuaSyntaxError(f"line {line}: unfinished string")
                if source[end] == "\\":
                    if source[end + 1] == "\n":
                        line += 1
                    end += 2; continue
                if source[end] == char:
                    break
                end += 1
            tokens.append(("string", source[position:end + 1], line)); position = end + 1; continue
        if char.isdigit() or (char == "." and position + 1 < len(source) and source[position + 1].isdigit()):
            match = numberPattern.match(source, position)
            tokens.append(("number", match.group(0), line)); position = match.end(); continue
        match = namePattern.match(source, position)
        if match:
            word = match.group(0)
            tokens.append(("keyword" if word in KEYWORDS else "name", word, line)); position = match.end(); continue
        for symbol in SYMBOLS:
            if source.startswith(symbol, position):
                tokens.append(("symbol", symbol, line)); position += len(symbol); break
        else:
            raise LuaSyntaxError(f"line {line}: unexpected character {char!r}")
    tokens.append(("eof", "<eof>", line))
    return tokens


class Parser:
    """Recursive-descent parser following the Lua 5.1 reference grammar."""

    def __init__(self, tokens):
        self.tokens, self.index = tokens, 0
        self.scopes = [set()]
        self.globalWrites, self.globalReads = {}, {}

    # [PSEUDO] Token helpers
    def peek(self, offset=0):
        return self.tokens[self.index + offset]

    def check(self, value):
        kind, tokenValue, _ = self.peek()
        return tokenValue == value and kind in ("keyword", "symbol")

    def accept(self, value):
        if self.check(value):
            self.index += 1
            return True
        return False

    def expect(self, value):
        if not self.accept(value):
            kind, tokenValue, line = self.peek()
            raise LuaSyntaxError(f"line {line}: expected {value!r} near {tokenValue!r}")

    def expectName(self):
        kind, value, line = self.peek()
        if kind != "name":
            raise LuaSyntaxError(f"line {line}: expected a name near {value!r}")
        self.index += 1
        return value, line

    # [PSEUDO] Scope helpers
    def declare(self, name):
        self.scopes[-1].add(name)

    def isLocal(self, name):
        return any(name in scope for scope in self.scopes)

    def useName(self, name, line, isWrite):
        if not self.isLocal(name):
            target = self.globalWrites if isWrite else self.globalReads
            target.setdefault(name, line)

    # [PSEUDO] Blocks and statements
    def block(self, names=()):
        self.scopes.append(set(names))
        while not self.blockEnds():
            if self.check("return"):
                self.index += 1
                if not self.blockEnds() and not self.check(";"):
                    self.exprList()
                self.accept(";")
                break
            if self.check("break"):
                self.index += 1
                self.accept(";")
                break
            self.statement()
            self.accept(";")
        self.scopes.pop()

    def blockEnds(self):
        kind, value, _ = self.peek()
        return kind == "eof" or (kind == "keyword" and value in ("end", "else", "elseif", "until"))

    def statement(self):
        kind, value, line = self.peek()
        if self.accept("if"):
            self.expr(); self.expect("then"); self.block()
            while self.accept("elseif"):
                self.expr(); self.expect("then"); self.block()
            if self.accept("else"):
                self.block()
            self.expect("end")
        elif self.accept("while"):
            self.expr(); self.expect("do"); self.block(); self.expect("end")
        elif self.accept("do"):
            self.block(); self.expect("end")
        elif self.accept("for"):
            firstName, _ = self.expectName()
            if self.accept("="):
                self.expr(); self.expect(","); self.expr()
                if self.accept(","):
                    self.expr()
                self.expect("do"); self.block([firstName]); self.expect("end")
            else:
                names = [firstName]
                while self.accept(","):
                    names.append(self.expectName()[0])
                self.expect("in"); self.exprList(); self.expect("do"); self.block(names); self.expect("end")
        elif self.accept("repeat"):
            self.scopes.append(set())
            while not self.blockEnds():
                if self.check("return") or self.check("break"):
                    self.index += 1
                    if self.peek()[1] not in ("until",):
                        if not self.blockEnds():
                            self.exprList()
                    break
                self.statement(); self.accept(";")
            self.expect("until"); self.expr()
            self.scopes.pop()
        elif self.accept("function"):
            name, nameLine = self.expectName()
            isMethod = False
            isPath = False
            while self.check(".") or self.check(":"):
                isMethod = self.check(":")
                self.index += 1
                self.expectName()
                isPath = True
                if isMethod:
                    break
            if isPath:
                self.useName(name, nameLine, False)
            else:
                self.useName(name, nameLine, True)
            self.functionBody(["self"] if isMethod else [])
        elif self.accept("local"):
            if self.accept("function"):
                name, _ = self.expectName()
                self.declare(name)
                self.functionBody([])
            else:
                names = [self.expectName()[0]]
                while self.accept(","):
                    names.append(self.expectName()[0])
                if self.accept("="):
                    self.exprList()
                for name in names:
                    self.declare(name)
        else:
            targets = [self.suffixedExpr(isTarget=True)]
            if self.check("=") or self.check(","):
                while self.accept(","):
                    targets.append(self.suffixedExpr(isTarget=True))
                self.expect("=")
                self.exprList()
                for target in targets:
                    if target[0] == "call":
                        raise LuaSyntaxError(f"line {line}: cannot assign to a function call")
                    if target[0] == "name":
                        self.useName(target[1], target[2], True)
                    elif target[0] == "name-read-pending":
                        pass
            else:
                if targets[0][0] != "call":
                    raise LuaSyntaxError(f"line {line}: syntax error near {self.peek()[1]!r} (statement is not a call)")

    def functionBody(self, names):
        self.expect("(")
        params = list(names)
        if not self.check(")"):
            while True:
                if self.accept("..."):
                    params.append("arg")
                    break
                params.append(self.expectName()[0])
                if not self.accept(","):
                    break
        self.expect(")")
        self.block(params)
        self.expect("end")

    # [PSEUDO] Expressions
    def exprList(self):
        self.expr()
        while self.accept(","):
            self.expr()

    def expr(self, limit=0):
        kind, value, _ = self.peek()
        if value in ("not", "-", "#") and kind in ("keyword", "symbol"):
            self.index += 1
            self.expr(UNARY_PRIORITY)
        else:
            self.simpleExpr()
        while True:
            kind, value, _ = self.peek()
            if kind not in ("keyword", "symbol") or value not in BINARY_PRIORITY:
                break
            left, right = BINARY_PRIORITY[value]
            if left <= limit:
                break
            self.index += 1
            self.expr(right)

    def simpleExpr(self):
        kind, value, line = self.peek()
        if kind in ("number", "string") or (kind == "keyword" and value in ("nil", "true", "false")) or value == "...":
            self.index += 1
        elif self.check("{"):
            self.tableConstructor()
        elif self.accept("function"):
            self.functionBody([])
        else:
            self.suffixedExpr()

    def primaryExpr(self):
        kind, value, line = self.peek()
        if kind == "name":
            self.index += 1
            return ("name", value, line)
        if self.accept("("):
            self.expr(); self.expect(")")
            return ("paren", None, line)
        raise LuaSyntaxError(f"line {line}: unexpected symbol near {value!r}")

    def suffixedExpr(self, isTarget=False):
        result = self.primaryExpr()
        isPlainName = result[0] == "name"
        rootName = result
        isSuffixed = False
        while True:
            if self.accept("."):
                self.expectName(); result = ("field", None, result[2]); isSuffixed = True
            elif self.accept("["):
                self.expr(); self.expect("]"); result = ("index", None, result[2]); isSuffixed = True
            elif self.accept(":"):
                self.expectName(); self.callArgs(); result = ("call", None, result[2]); isSuffixed = True
            elif self.check("(") or self.check("{") or self.peek()[0] == "string":
                self.callArgs(); result = ("call", None, result[2]); isSuffixed = True
            else:
                break
        if isPlainName and isSuffixed:
            self.useName(rootName[1], rootName[2], False)
        elif isPlainName and not (isTarget and (self.check("=") or self.check(","))):
            self.useName(rootName[1], rootName[2], False)
        return result

    def callArgs(self):
        if self.peek()[0] == "string":
            self.index += 1
        elif self.check("{"):
            self.tableConstructor()
        else:
            self.expect("(")
            if not self.check(")"):
                self.exprList()
            self.expect(")")

    def tableConstructor(self):
        self.expect("{")
        while not self.check("}"):
            if self.accept("["):
                self.expr(); self.expect("]"); self.expect("="); self.expr()
            elif self.peek()[0] == "name" and self.peek(1)[1] == "=" and self.peek(1)[0] == "symbol":
                self.index += 2; self.expr()
            else:
                self.expr()
            if not (self.accept(",") or self.accept(";")):
                break
        self.expect("}")


def main(argv):
    """Check one Lua file; print errors and unexpected globals."""
    # [PSEUDO] BEGIN FUNCTION main
    if len(argv) < 2:
        print("usage: lua51_check.py <file.lua> [allowed-globals.txt]")
        return 1
    source = open(argv[1], encoding="utf-8").read()
    allowed = set()
    if len(argv) > 2:
        allowed = {w for w in open(argv[2], encoding="utf-8").read().split() if not w.startswith("#")}
    try:
        parser = Parser(tokenize(source))
        parser.block()
        if parser.peek()[0] != "eof":
            raise LuaSyntaxError(f"line {parser.peek()[2]}: '<eof>' expected near {parser.peek()[1]!r}")
    except LuaSyntaxError as error:
        print("SYNTAX ERROR", error)
        return 1
    print("syntax OK")
    print("global writes:", ", ".join(f"{n}@{l}" for n, l in sorted(parser.globalWrites.items())) or "none")
    unexpected = sorted(n for n in parser.globalReads if n not in allowed and n not in parser.globalWrites)
    print("global reads not in allow-list:", ", ".join(f"{n}@{parser.globalReads[n]}" for n in unexpected) or "none")
    return 1 if unexpected else 0
    # [PSEUDO] END FUNCTION main


if __name__ == "__main__":
    sys.exit(main(sys.argv))
# [PSEUDO] END PROGRAM
