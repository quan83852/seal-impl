module seal::subscription;

use seal::utils::is_prefix;
use std::string::String;
use sui::clock::Clock;
use sui::coin::Coin;
use sui::dynamic_field as df;
use sui::sui::SUI;

const EInvalidCap: u64 = 0;
const EInvalidFee: u64 = 1;
const ENoAccess: u64 = 2;
const MARKER: u64 = 3;

public struct Post has key {
    id: UID,
    fee: u64,
    ttl: u64,
    owner: address,
    content: String,
}

public struct Subscription has key {
    id: UID,
    post_id: ID,
    created_at: u64,
}

public struct Cap has key {
    id: UID,
    post_id: ID,
}

public fun create_post(fee: u64, ttl: u64, content: String, ctx: &mut TxContext): Cap {
    let post = Post {
        id: object::new(ctx),
        fee: fee,
        ttl: ttl,
        owner: ctx.sender(),
        content: content,
    };
    let cap = Cap {
        id: object::new(ctx),
        post_id: object::id(&post),
    };
    transfer::share_object(post);
    cap
}

entry fun create_post_entry(fee: u64, ttl: u64, content: String, ctx: &mut TxContext) {
    transfer::transfer(create_post(fee, ttl, content, ctx), ctx.sender());
}

public fun subscribe(fee: Coin<SUI>, post: &Post, c: &Clock, ctx: &mut TxContext): Subscription {
    assert!(fee.value() == post.fee, EInvalidFee);
    transfer::public_transfer(fee, post.owner);
    Subscription {
        id: object::new(ctx),
        post_id: object::id(post),
        created_at: c.timestamp_ms(),
    }
}

public fun transfer(sub: Subscription, to: address) {
    transfer::transfer(sub, to);
}

entry fun seal_approve(id: vector<u8>, sub: &Subscription, post: &Post, c: &Clock) {
    assert!(approve_internal(id, sub, post, c), ENoAccess);
}

/// Encapsulate a blob into a Sui object and attach it to the Subscription
public fun publish(post: &mut Post, cap: &Cap, blob_id: String) {
    assert!(cap.post_id == object::id(post), EInvalidCap);
    df::add(&mut post.id, blob_id, MARKER);
}

fun approve_internal(id: vector<u8>, sub: &Subscription, post: &Post, c: &Clock): bool {
    if (object::id(post) != sub.post_id) {
        return false
    };
    if (c.timestamp_ms() > sub.created_at + post.ttl) {
        return false
    };

    // Check if the id has the right prefix
    is_prefix(post.id.to_bytes(), id)
}
