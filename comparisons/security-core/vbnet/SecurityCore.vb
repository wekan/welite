' WeKan Security Core. The role and fact order matches WeLite secvec.py.
' Only trusted adapters may construct this mask. No heap or VB runtime needed.
Public Class SecurityCore
    Public Const NoRole As Integer = 0
    Public Const Reader As Integer = 1
    Public Const AssignedReader As Integer = 2
    Public Const AssignedEditor As Integer = 3
    Public Const Editor As Integer = 4
    Public Const Manager As Integer = 5

    Public Const ReadBoard As Integer = 1
    Public Const WriteBoard As Integer = 2
    Public Const ReadCard As Integer = 3
    Public Const EditCard As Integer = 4
    Public Const MoveCard As Integer = 5
    Public Const DeleteCard As Integer = 6
    Public Const DeleteList As Integer = 7
    Public Const ExportBoard As Integer = 8
    Public Const ManageMembers As Integer = 9
    Public Const GrantDomain As Integer = 10

    Public Const LiveBoard As Integer = 1
    Public Const ActiveGrant As Integer = 2
    Public Const VisibleBoard As Integer = 4
    Public Const Assigned As Integer = 8
    Public Const CardPermission As Integer = 16
    Public Const SourceListPermission As Integer = 32
    Public Const DestinationListPermission As Integer = 64
    Public Const AllCardsAllowed As Integer = 128
    Public Const VerifiedEmail As Integer = 256
    Public Const DomainMatches As Integer = 512

    Public Shared Function Allows(op As Integer, role As Integer, facts As Integer) As Boolean
        If role < NoRole OrElse role > Manager OrElse facts < 0 OrElse facts > 1023 Then Return False
        If (facts And LiveBoard) = 0 Then Return False
        If op = ReadBoard AndAlso role = NoRole Then Return (facts And VisibleBoard) <> 0
        If (facts And ActiveGrant) = 0 Then Return False
        Dim writer = role = Editor OrElse role = Manager
        Dim fullRead = writer OrElse role = Reader
        Select Case op
            Case ReadBoard
                Return fullRead
            Case WriteBoard
                Return writer
            Case ReadCard
                If (facts And CardPermission) = 0 Then Return False
                Return fullRead OrElse ((role = AssignedReader OrElse role = AssignedEditor) AndAlso (facts And Assigned) <> 0)
            Case EditCard, MoveCard, DeleteCard
                If Not writer AndAlso (role <> AssignedEditor OrElse (facts And Assigned) = 0) Then Return False
                If (facts And CardPermission) = 0 OrElse (facts And SourceListPermission) = 0 Then Return False
                Return op <> MoveCard OrElse (facts And DestinationListPermission) <> 0
            Case DeleteList
                Return writer AndAlso (facts And SourceListPermission) <> 0 AndAlso (facts And AllCardsAllowed) <> 0
            Case ExportBoard
                Return fullRead AndAlso (facts And AllCardsAllowed) <> 0
            Case ManageMembers
                Return role = Manager
            Case GrantDomain
                Return (facts And VerifiedEmail) <> 0 AndAlso (facts And DomainMatches) <> 0
        End Select
        Return False
    End Function
End Class
