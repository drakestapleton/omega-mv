// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// Zero-heap, 100% bounds-checked Rust control for bench/maze_race/.
// Uses flat CSR adjacency built once from stdin and fresh stack arrays per BFS call.
// Zero `unsafe`. Produces byte-for-byte identical output to race.rt.
#![forbid(unsafe_code)]

use std::io::{self, Read};
use std::time::Instant;

fn bfs_small(
    offsets: &[usize],
    adj: &[usize],
    start: usize,
    goal: usize,
    record: bool,
) -> usize {
    let mut parent = [usize::MAX; 128];
    let mut queue = [0usize; 128];
    let mut path = [0usize; 128];
    let mut qhead = 0usize;
    let mut qtail = 1usize;
    queue[0] = start;
    parent[start] = start;
    while qhead < qtail {
        let u = queue[qhead];
        qhead += 1;
        if record {
            println!("{} {}", u, parent[u]);
        }
        if u == goal {
            let mut plen = 0usize;
            let mut at = goal;
            path[plen] = at;
            plen += 1;
            while at != start {
                at = parent[at];
                path[plen] = at;
                plen += 1;
            }
            path[..plen].reverse();
            if record {
                println!("path {:?}", &path[..plen]);
            }
            return plen;
        }
        let ei_start = offsets[u];
        let ei_end = offsets[u + 1];
        for ei in ei_start..ei_end {
            let v = adj[ei];
            if parent[v] == usize::MAX {
                parent[v] = u;
                queue[qtail] = v;
                qtail += 1;
            }
        }
    }
    if record {
        println!("path []");
    }
    0
}

fn bfs_large(
    offsets: &[usize],
    adj: &[usize],
    start: usize,
    goal: usize,
    record: bool,
) -> usize {
    let mut parent = [usize::MAX; 4096];
    let mut queue = [0usize; 4096];
    let mut path = [0usize; 4096];
    let mut qhead = 0usize;
    let mut qtail = 1usize;
    queue[0] = start;
    parent[start] = start;
    while qhead < qtail {
        let u = queue[qhead];
        qhead += 1;
        if record {
            println!("{} {}", u, parent[u]);
        }
        if u == goal {
            let mut plen = 0usize;
            let mut at = goal;
            path[plen] = at;
            plen += 1;
            while at != start {
                at = parent[at];
                path[plen] = at;
                plen += 1;
            }
            path[..plen].reverse();
            if record {
                println!("path {:?}", &path[..plen]);
            }
            return plen;
        }
        let ei_start = offsets[u];
        let ei_end = offsets[u + 1];
        for ei in ei_start..ei_end {
            let v = adj[ei];
            if parent[v] == usize::MAX {
                parent[v] = u;
                queue[qtail] = v;
                qtail += 1;
            }
        }
    }
    if record {
        println!("path []");
    }
    0
}

fn bfs(count: usize, offsets: &[usize], adj: &[usize], start: usize, goal: usize, record: bool) -> usize {
    if count <= 128 {
        bfs_small(offsets, adj, start, goal, record)
    } else {
        bfs_large(offsets, adj, start, goal, record)
    }
}

fn main() {
    let mut text = String::new();
    io::stdin().read_to_string(&mut text).unwrap();
    let mut input = text.split_whitespace().map(|s| s.parse::<usize>().unwrap());
    let count = input.next().unwrap();
    let start = input.next().unwrap();
    let goal = input.next().unwrap();
    let repeats = input.next().unwrap();
    assert!(count <= 4096 && start < count && goal < count);
    let mut offsets = Vec::with_capacity(count + 1);
    let mut adj = Vec::new();
    offsets.push(0);
    for _ in 0..count {
        let degree = input.next().unwrap();
        for _ in 0..degree {
            adj.push(input.next().unwrap());
        }
        offsets.push(adj.len());
    }
    let sol_len = bfs(count, &offsets, &adj, start, goal, true);
    let mut total: usize = 0;
    let begin = Instant::now();
    for _ in 0..repeats {
        total += bfs(count, &offsets, &adj, start, goal, false);
    }
    let elapsed = begin.elapsed();
    assert_eq!(total, sol_len * repeats);
    println!("{} {} {}", total, elapsed.as_secs(), elapsed.subsec_nanos());
}
