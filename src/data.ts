import type { Match, Player, PlayerStats } from './types'

const key = 'mejenga-stats-v3'
const previousKeys = ['mejenga-stats-v1', 'mejenga-stats-v2']
const defaultPlayers: Player[] = ['pelon','daniel','pablo','aldo','ian','janro','gabriel','jeff'].map(name => ({ id: crypto.randomUUID(), name, is_active: true, created_at: new Date().toISOString() }))
type State = { players: Player[]; matches: Match[] }
export function loadState(): State {
  // Clear earlier test rosters/matches once so the app starts with the requested roster.
  try { previousKeys.forEach(previousKey => localStorage.removeItem(previousKey)) } catch { /* storage may be unavailable */ }
  try { const raw = localStorage.getItem(key); if (raw) return JSON.parse(raw) as State } catch { /* recover with the default roster */ }
  const initial = { players: defaultPlayers, matches: [] }; localStorage.setItem(key, JSON.stringify(initial)); return initial
}
export function saveState(state: State) { localStorage.setItem(key, JSON.stringify(state)) }
export function scores(match: Match) { return { A: match.participants.filter(p => p.team === 'A').reduce((n,p) => n+p.goals,0), B: match.participants.filter(p => p.team === 'B').reduce((n,p) => n+p.goals,0) } }
export function winner(match: Match): 'A' | 'B' | 'Empate' { const s=scores(match); return s.A>s.B?'A':s.B>s.A?'B':'Empate' }
export function playerStats(players: Player[], matches: Match[]): PlayerStats[] {
 return players.map(player => { const games=matches.filter(m=>m.participants.some(p=>p.player_id===player.id)); const goals=games.reduce((n,m)=>n+(m.participants.find(p=>p.player_id===player.id)?.goals ?? 0),0); const wins=games.filter(m=>m.participants.some(p=>p.player_id===player.id&&p.team===winner(m))).length; return {player,played:games.length,wins,losses:games.length-wins,goals,winRate:games.length?wins/games.length*100:0,average:games.length?goals/games.length:0} }).sort((a,b)=>b.wins-a.wins||b.winRate-a.winRate||b.goals-a.goals)
}
