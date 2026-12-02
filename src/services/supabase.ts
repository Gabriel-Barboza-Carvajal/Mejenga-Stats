import { createClient, type SupabaseClient } from '@supabase/supabase-js'
import type { Match, Participant, Player } from '../types'

const url = import.meta.env.VITE_SUPABASE_URL?.trim()
const publicKey = (import.meta.env.VITE_SUPABASE_ANON_KEY || import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY)?.trim()

export const supabaseClient: SupabaseClient | null = url && publicKey
  ? createClient(url, publicKey, { auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false } })
  : null

type MatchRow = Omit<Match, 'participants'> & { match_players: Participant[] }

export async function loadSupabaseState(): Promise<{ players: Player[]; matches: Match[] }> {
  if (!supabaseClient) throw new Error('Falta configurar Supabase en .env.local.')
  const [playersResult, matchesResult] = await Promise.all([
    supabaseClient.from('players').select('id,name,is_active,created_at').order('name'),
    supabaseClient.from('matches').select('id,played_at,target_goals,created_at,match_players(player_id,team,goals)').order('played_at', { ascending: false }),
  ])
  if (playersResult.error) throw playersResult.error
  if (matchesResult.error) throw matchesResult.error
  const players = (playersResult.data ?? []) as unknown as Player[]
  const rows = (matchesResult.data ?? []) as unknown as MatchRow[]
  const matches: Match[] = rows.map(({ match_players, ...match }) => ({ ...match, participants: match_players ?? [] }))
  return { players, matches }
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
