// Shared native asset catalogue inventory; IDs are stable League raw values.
export const leagueArtFiles=[...Array.from({length:10},(_,i)=>`${i+1}.png`),'mist.png']
export const leagueArtPaths=leagueArtFiles.map(file=>'league-art/'+file)
