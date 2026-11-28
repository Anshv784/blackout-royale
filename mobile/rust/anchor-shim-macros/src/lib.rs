//! Stand-ins for the Anchor attribute macros the program's `state.rs` uses, so the same file
//! compiles into the native client. Only the memory layout matters here: `#[account(zero_copy)]`
//! and `#[zero_copy]` become plain `repr(C)` Pod structs (as Anchor makes them), `#[account]`
//! becomes a plain struct (those borsh accounts are decoded by hand on the client).
use proc_macro::TokenStream;
use quote::quote;
use syn::{parse_macro_input, DeriveInput, LitStr};

fn pod(item: TokenStream) -> TokenStream {
    let input = parse_macro_input!(item as DeriveInput);
    let name = &input.ident;
    quote! {
        #[derive(Clone, Copy)]
        #[repr(C)]
        #input
        unsafe impl ::bytemuck::Zeroable for #name {}
        unsafe impl ::bytemuck::Pod for #name {}
    }
    .into()
}

#[proc_macro_attribute]
pub fn account(attr: TokenStream, item: TokenStream) -> TokenStream {
    if attr.to_string().contains("zero_copy") {
        return pod(item);
    }
    let input = parse_macro_input!(item as DeriveInput);
    quote! {
        #[derive(Clone, Debug, Default)]
        #input
    }
    .into()
}

#[proc_macro_attribute]
pub fn zero_copy(_attr: TokenStream, item: TokenStream) -> TokenStream {
    pod(item)
}

/// `pubkey!("base58")` → a `Pubkey` constant, decoded at compile time.
#[proc_macro]
pub fn pubkey(input: TokenStream) -> TokenStream {
    let s = parse_macro_input!(input as LitStr);
    let bytes = bs58::decode(s.value()).into_vec().expect("bad base58 in pubkey!");
    assert_eq!(bytes.len(), 32, "pubkey! needs 32 bytes");
    quote! { ::anchor_lang::prelude::Pubkey::new_from_array([#(#bytes),*]) }.into()
}
