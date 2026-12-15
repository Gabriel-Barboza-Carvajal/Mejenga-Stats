import { createClient, type SupabaseClient } from '@supabase/supabase-js'
import type { Match, Participant, Player } from '../types'

const url = import.meta.env.VITE_SUPABASE_URL?.trim()
const publicKey = (import.meta.env.VITE_SUPABASE_ANON_KEY || import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY)?.trim()

export const supabaseClient: SupabaseClient | null = url && publicKey
  ? createClient(url, publicKey, { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true } })
  : null

type MatchRow = Omit<Match, 'participants'> & { match_players: Participant[] }
type LegacyState = { players: Player[]; matches: Match[] }

function matchSignature(match: Match): string {
  const participants = match.participants.map(player => `${player.player_id}:${player.team}:${player.goals}`).sort().join('|')
  return `${match.played_at}:${match.target_goals}:${participants}`
}

export async function loadSupabaseState(): Promise<{ players: Player[]; matches: Match[] }> {
  if (!supabaseClient) throw new Error('Falta configurar Supabase en .env.local.')
  const [playersResult, matchesResult] = await Promise.all([
    supabaseClient.from('players').select('id,name,is_active,created_at').order('name'),
    supabaseClient.from('matches').select('id,played_at,target_goals,created_at,match_players!match_players_match_group_fk(player_id,team,goals)').order('played_at', { ascending: false }),
  ])
  if (playersResult.error) throw playersResult.error
  if (matchesResult.error) throw matchesResult.error
  const players = (playersResult.data ?? []) as unknown as Player[]
  const rows = (matchesResult.data ?? []) as unknown as MatchRow[]
  const matches: Match[] = rows.map(({ match_players, ...match }) => ({ ...match, participants: match_players ?? [] }))
  return { players, matches }
}

export type PublicGroup = { id: string; name: string; created_at: string; active_players: number; match_count: number; total_goals: number; average_goals_per_match: number }
export type PublicPlayerStats = { group_id: string; player_id: string; name: string; played: number; wins: number; losses: number; goals: number; win_rate: number; average_goals: number }

export async function loadPublicGroups(): Promise<PublicGroup[]> {
  if (!supabaseClient) throw new Error('Falta configurar Supabase.')
  const { data, error } = await supabaseClient.from('public_groups').select('id,name,created_at,active_players,match_count,total_goals,average_goals_per_match').order('name')
  if (error) throw error
  return (data ?? []) as PublicGroup[]
}

export async function loadPublicGroupStats(groupId: string): Promise<PublicPlayerStats[]> {
  if (!supabaseClient) throw new Error('Falta configurar Supabase.')
  const { data, error } = await supabaseClient.from('public_group_statistics').select('group_id,player_id,name,played,wins,losses,goals,win_rate,average_goals').eq('group_id', groupId).order('wins', { ascending: false }).order('win_rate', { ascending: false })
  if (error) throw error
  return (data ?? []) as PublicPlayerStats[]
}

export async function persistSupabaseState(previous: { players: Player[]; matches: Match[] }, next: { players: Player[]; matches: Match[] }): Promise<{ players: Player[]; matches: Match[] }> {
  if (!supabaseClient) throw new Error('Falta configurar Supabase en .env.local.')

  for (const player of next.players) {
    const oldPlayer = previous.players.find(item => item.id === player.id)
    if (!oldPlayer) {
      const { error } = await supabaseClient.from('players').insert(player)
      if (error) throw error
    } else if (oldPlayer.name !== player.name || oldPlayer.is_active !== player.is_active) {
      const { error } = await supabaseClient.from('players').update({ name: player.name, is_active: player.is_active }).eq('id', player.id)
      if (error) throw error
    }
  }

  for (const oldMatch of previous.matches) {
    if (!next.matches.some(match => match.id === oldMatch.id)) {
      const { error } = await supabaseClient.from('matches').delete().eq('id', oldMatch.id)
      if (error) throw error
    }
  }

  let savedMatches = [...next.matches]
  for (const match of next.matches) {
    const oldMatch = previous.matches.find(item => item.id === match.id)
    if (!oldMatch || JSON.stringify(oldMatch) !== JSON.stringify(match)) {
      const { data, error } = await supabaseClient.rpc('save_match', {
        p_match_id: oldMatch ? match.id : null,
        p_played_at: match.played_at,
        p_target_goals: match.target_goals,
        p_participants: match.participants,
      })
      if (error) throw error
      if (!oldMatch && typeof data === 'string') {
        savedMatches = savedMatches.map(item => item.id === match.id ? { ...item, id: data } : item)
      }
    }
  }

  return { ...next, matches: savedMatches }
}

/** One-time import of the previous browser-only dataset, after remote data is loaded. */
export async function migrateLegacyLocalData(remote: { players: Player[]; matches: Match[] }): Promise<{ state: { players: Player[]; matches: Match[] }; importedPlayers: number; importedMatches: number }> {
  const legacyKey = 'mejenga-stats-v3'
  const markerKey = 'mejenga-supabase-migration-v1'
  if (localStorage.getItem(markerKey)) return { state: remote, importedPlayers: 0, importedMatches: 0 }
  const raw = localStorage.getItem(legacyKey)
  if (!raw) return { state: remote, importedPlayers: 0, importedMatches: 0 }

  const legacy = JSON.parse(raw) as LegacyState
  if (!Array.isArray(legacy.players) || !Array.isArray(legacy.matches)) throw new Error('Los datos locales anteriores no tienen un formato válido; se conservaron sin cambios.')

  const players = [...remote.players]
  const playerIdMap = new Map<string, string>()
  const playerNames = new Map(players.map(player => [player.name.trim().toLocaleLowerCase(), player]))
  let importedPlayers = 0
  for (const oldPlayer of legacy.players) {
    const existing = playerNames.get(oldPlayer.name.trim().toLocaleLowerCase())
    if (existing) {
      playerIdMap.set(oldPlayer.id, existing.id)
      if (existing.is_active !== oldPlayer.is_active) {
        const updated = { ...existing, is_active: oldPlayer.is_active }
        players[players.findIndex(player => player.id === existing.id)] = updated
        playerNames.set(updated.name.trim().toLocaleLowerCase(), updated)
      }
    } else {
      const imported = { ...oldPlayer, id: crypto.randomUUID() }
      players.push(imported)
      playerNames.set(imported.name.trim().toLocaleLowerCase(), imported)
      playerIdMap.set(oldPlayer.id, imported.id)
      importedPlayers++
    }
  }

  const existingMatchSignatures = new Set(remote.matches.map(matchSignature))
  const matches = [...remote.matches]
  let importedMatches = 0
  for (const oldMatch of legacy.matches) {
    const participants = oldMatch.participants.map(participant => {
      const playerId = playerIdMap.get(participant.player_id)
      if (!playerId) throw new Error('Hay un partido local con un jugador desconocido. Los datos locales se conservaron.')
      return { ...participant, player_id: playerId }
    })
    const importedMatch: Match = { ...oldMatch, id: crypto.randomUUID(), participants }
    const signature = matchSignature(importedMatch)
    if (existingMatchSignatures.has(signature)) continue
    matches.push(importedMatch)
    existingMatchSignatures.add(signature)
    importedMatches++
  }

  const state = importedPlayers || importedMatches || players.some(player => {
    const remotePlayer = remote.players.find(item => item.id === player.id)
    return remotePlayer && remotePlayer.is_active !== player.is_active
  }) ? await persistSupabaseState(remote, { players, matches }) : remote
  localStorage.setItem(markerKey, 'completed')
  return { state, importedPlayers, importedMatches }
}
