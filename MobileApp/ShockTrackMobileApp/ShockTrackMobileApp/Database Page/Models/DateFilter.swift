//
//  DateFilter.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//


enum DateFilter: String, CaseIterable, Identifiable {
    case any = "Any time"
    case week = "Last 7 days"
    case month = "Last 30 days"
    case year = "This year"
    case custom = "Custom range"

    var id: String { rawValue }
}